"""FastAPI middleware — auth, CORS, rate limiting.

The JWT authentication is implemented via FastAPI dependency injection
rather than a global middleware, allowing public endpoints (like health)
to remain unauthenticated.

See app/middleware/auth.py for the Firebase token verification.
"""
