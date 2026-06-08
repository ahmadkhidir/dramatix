"""WebSocket endpoint for generation progress streaming.

Streams generation status to the Flutter client without polling.
For Slice 1.8 (Stage 1), provides real-time progress updates as
segment status changes. Full protocol implementation in Slice 1.9
and 1.11.

Protocol documented in docs/Dramatix/architecture.md#websocket-protocol.

Endpoint: ws://host/ws?token=<JWT>
Auth: JWT validated on upgrade
Reconnection: Client sends lastSeq on reconnect
"""

import asyncio
import json
from typing import Any

from fastapi import APIRouter, WebSocket, WebSocketDisconnect
from starlette.websockets import WebSocketState

from app.middleware.auth import _get_firebase_app, _mock_verify_token

try:
    from firebase_admin import auth as firebase_auth
except ImportError:
    firebase_auth = None  # type: ignore[assignment]

router = APIRouter()

# ---------------------------------------------------------------------------
# Connection manager — simple in-memory registry
# ---------------------------------------------------------------------------


class ConnectionManager:
    """Manages active WebSocket connections grouped by story and user.

    In production, this would be backed by Redis pub/sub or DynamoDB
    to support multiple Lambda instances. For MVP, in-memory storage
    is sufficient for local development.
    """

    def __init__(self) -> None:
        # story_id -> list of (websocket, user_id) tuples
        self._story_subscribers: dict[str, list[tuple[WebSocket, str]]] = {}
        # Global counter for event sequence numbers
        self._seq: int = 0

    async def connect(self, websocket: WebSocket, story_id: str, user_id: str) -> None:
        """Accept a WebSocket connection and register for story updates.

        Args:
            websocket: The WebSocket connection.
            story_id: The story the client wants updates for.
            user_id: Authenticated user ID (Firebase UID).
        """
        await websocket.accept()
        if story_id not in self._story_subscribers:
            self._story_subscribers[story_id] = []
        self._story_subscribers[story_id].append((websocket, user_id))

    def disconnect(self, websocket: WebSocket, story_id: str) -> None:
        """Remove a WebSocket connection from the registry.

        Args:
            websocket: The WebSocket connection to remove.
            story_id: The story the connection was subscribed to.
        """
        if story_id in self._story_subscribers:
            self._story_subscribers[story_id] = [
                (ws, uid)
                for ws, uid in self._story_subscribers[story_id]
                if ws != websocket
            ]
            if not self._story_subscribers[story_id]:
                del self._story_subscribers[story_id]

    async def send_event(
        self,
        story_id: str,
        event: dict[str, Any],
    ) -> None:
        """Send a structured event to all subscribers of a story.

        Each event gets a monotonically increasing sequence number
        for reconnection support.

        Args:
            story_id: The story to broadcast to.
            event: Event dict with type-specific payload.
        """
        self._seq += 1
        event["seq"] = self._seq

        subscribers = self._story_subscribers.get(story_id, [])
        message = json.dumps(event)

        for ws, _ in subscribers:
            if ws.client_state == WebSocketState.CONNECTED:
                try:
                    await ws.send_text(message)
                except Exception:
                    self.disconnect(ws, story_id)

    async def send_to_story(self, story_id: str, event_type: str, payload: dict) -> None:
        """Convenience method to send a typed event to a story's subscribers.

        Args:
            story_id: The story to broadcast to.
            event_type: Event type string (e.g., "generation:status").
            payload: Event-specific payload dict.
        """
        await self.send_event(story_id, {**payload, "type": event_type})

    async def heartbeat(self) -> None:
        """Send periodic heartbeat to all connections to keep them alive."""
        heartbeat_event = {"type": "heartbeat", "ts": int(asyncio.get_event_loop().time())}
        self._seq += 1
        heartbeat_event["seq"] = self._seq

        message = json.dumps(heartbeat_event)
        for subscribers in list(self._story_subscribers.values()):
            for ws, _ in subscribers:
                if ws.client_state == WebSocketState.CONNECTED:
                    try:
                        await ws.send_text(message)
                    except Exception:
                        pass


# Singleton connection manager
manager = ConnectionManager()


# ---------------------------------------------------------------------------
# WebSocket route
# ---------------------------------------------------------------------------


@router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket, token: str = ""):
    """WebSocket endpoint for generation progress streaming.

    Authenticates via JWT in the query parameter, then subscribes
    the client to progress events for the specified story.

    Query params:
        token: Firebase JWT for authentication.
        story_id: Optional story UUID to subscribe to.

    Protocol:
        Client sends: {"type": "subscribe", "story_id": "uuid"}
        Server sends events per the WebSocket protocol spec.
    """
    # Authenticate the connection
    if not token:
        await websocket.close(code=4401, reason="Missing authentication token")
        return

    try:
        token_data = _verify_ws_token(token)
    except Exception:
        await websocket.close(code=4401, reason="Invalid authentication token")
        return

    user_id = token_data.get("uid", "unknown")
    current_story_id: str | None = None

    try:
        # Wait for the client to send a subscribe message
        while True:
            try:
                data = await asyncio.wait_for(
                    websocket.receive_text(), timeout=30
                )
            except asyncio.TimeoutError:
                # Send heartbeat and continue
                if websocket.client_state == WebSocketState.CONNECTED:
                    await websocket.send_text(
                        json.dumps({"type": "heartbeat", "seq": manager._seq})
                    )
                continue

            try:
                message = json.loads(data)
            except json.JSONDecodeError:
                await websocket.send_text(
                    json.dumps({
                        "type": "error",
                        "seq": manager._seq + 1,
                        "message": "Invalid JSON",
                    })
                )
                continue

            msg_type = message.get("type", "")

            if msg_type == "subscribe":
                story_id = message.get("story_id", "")
                if story_id:
                    # Unsubscribe from previous story if any
                    if current_story_id:
                        manager.disconnect(websocket, current_story_id)

                    await manager.connect(websocket, story_id, user_id)
                    current_story_id = story_id

                    # Send acknowledgement
                    manager._seq += 1
                    await websocket.send_text(
                        json.dumps({
                            "type": "subscribed",
                            "seq": manager._seq,
                            "story_id": story_id,
                        })
                    )

            elif msg_type == "unsubscribe":
                if current_story_id:
                    manager.disconnect(websocket, current_story_id)
                    current_story_id = None

            elif msg_type == "ping":
                manager._seq += 1
                await websocket.send_text(
                    json.dumps({"type": "pong", "seq": manager._seq})
                )

    except WebSocketDisconnect:
        pass
    finally:
        if current_story_id:
            manager.disconnect(websocket, current_story_id)


# ---------------------------------------------------------------------------
# Helper — WebSocket token verification
# ---------------------------------------------------------------------------


def _verify_ws_token(token: str) -> dict:
    """Verify a Firebase JWT for WebSocket authentication.

    Unlike the REST middleware (which uses FastAPI Depends), WebSocket
    endpoints receive the token as a query parameter and must verify
    it directly.

    Args:
        token: Raw JWT string from the query parameter.

    Returns:
        Decoded Firebase token dict with uid, email, etc.

    Raises:
        Exception: If the token is invalid or verification fails.
    """
    firebase_app = _get_firebase_app()

    if firebase_app is None or firebase_auth is None:
        # Mock mode for local development without Firebase
        return _mock_verify_token(token)

    try:
        decoded = firebase_auth.verify_id_token(token, app=firebase_app)
        return decoded
    except Exception as e:
        raise Exception(f"Token verification failed: {e}") from e
