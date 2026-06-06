"""Service layer — injectable business logic classes.

All services extend BaseService and contain domain logic.
Route handlers are thin — validate input, call service, return response.
"""


class BaseService:
    """Base class for all injectable service classes.

    Provides shared lifecycle hooks (init, dispose) and common
    dependencies like database session, Redis client, etc.
    """

    def __init__(self) -> None:
        self._initialized = False

    async def initialize(self) -> None:
        """Initialize service resources (connections, caches)."""
        self._initialized = True

    async def dispose(self) -> None:
        """Clean up service resources."""
        self._initialized = False
