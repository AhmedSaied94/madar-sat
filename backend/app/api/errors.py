"""Exception hierarchy and handlers that turn every error into the envelope.

Codes are stable (contracts/public-api-v1.md#errors). No response body ever contains
a traceback: unhandled errors are logged with a request id and answered with a bare
``internal_error``.
"""

from __future__ import annotations

import logging
import uuid
from typing import Any

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint
from starlette.responses import Response

from app.api.cache import CachedResponse
from app.api.envelope import fail

logger = logging.getLogger("madar.api")


class ApiError(Exception):
    """An error with a stable code, mapped to the envelope by the handler."""

    def __init__(
        self,
        status_code: int,
        code: str,
        message: str = "",
        meta: dict[str, Any] | None = None,
        headers: dict[str, str] | None = None,
    ) -> None:
        super().__init__(message or code)
        self.status_code = status_code
        self.code = code
        self.message = message or code
        self.meta = meta or {}
        self.headers = headers or {}


class EntityNotFound(ApiError):
    def __init__(self, code: str, message: str = "") -> None:
        super().__init__(404, code, message)


# --- D2 admin errors (contracts/admin-api.md#errors-added-on-d2) ---------------------

ADMIN_ENTITY_NOT_FOUND_CODES = (
    "match_not_found",
    "team_not_found",
    "competition_not_found",
    "satellite_not_found",
    "channel_not_found",
    "commentator_not_found",
    "hidden_name_not_found",
    "broadcast_preset_not_found",
)


def unauthenticated(code: str = "unauthenticated") -> ApiError:
    """``unauthenticated`` or ``token_expired`` (401)."""
    return ApiError(401, code)


def forbidden(required_role: str) -> ApiError:
    return ApiError(403, "forbidden", meta={"required_role": required_role})


def password_change_required() -> ApiError:
    """A flagged account may only reach ``auth/me``, ``auth/change-password``, refresh and logout (R19)."""
    return ApiError(403, "password_change_required")


def precondition_required() -> ApiError:
    return ApiError(428, "precondition_required")


def edit_conflict(
    current_etag: str,
    changed_by: dict[str, str] | None,
    changed_at: str | None,
    stale_ids: list[int] | None = None,
) -> ApiError:
    """``409 edit_conflict``; ``stale_ids`` is set only by bulk requests."""
    meta: dict[str, Any] = {"current_etag": current_etag, "changed_by": changed_by, "changed_at": changed_at}
    if stale_ids is not None:
        meta["stale_ids"] = stale_ids
    return ApiError(409, "edit_conflict", meta=meta)


def in_use(usage: dict[str, int]) -> ApiError:
    return ApiError(409, "in_use", meta={"usage": usage})


def already_exists(field: str) -> ApiError:
    return ApiError(409, "already_exists", meta={"field": field})


def file_too_large(max_bytes: int) -> ApiError:
    return ApiError(413, "file_too_large", meta={"max_bytes": max_bytes})


def unsupported_media_type() -> ApiError:
    return ApiError(415, "unsupported_media_type")


def media_invalid() -> ApiError:
    return ApiError(422, "media_invalid")


def validation_failed(errors: list[dict[str, Any]]) -> ApiError:
    """``422 validation_error`` with a ``meta.errors[]`` list (same shape as the request validator's)."""
    return ApiError(422, "validation_error", "invalid request", {"errors": errors})


# --- D3 errors (contracts/public-devices.md, contracts/admin-api.md) -----------------


def rate_limited(retry_after_s: int) -> ApiError:
    """``429 rate_limited`` with ``Retry-After`` and ``meta.retry_after_s`` (research R11)."""
    return ApiError(
        429,
        "rate_limited",
        "too many requests",
        {"retry_after_s": retry_after_s},
        headers={"Retry-After": str(retry_after_s)},
    )


def unknown_follow_target(unknown: dict[str, list[int]]) -> ApiError:
    """``422 unknown_follow_target``; ``unknown`` holds only the kinds that had unknown ids."""
    return ApiError(422, "unknown_follow_target", "unknown follow target", {"unknown": unknown})


def too_many_follows(maximum: int) -> ApiError:
    return ApiError(422, "too_many_follows", "too many follows", {"max": maximum})


def unknown_satellite(ids: list[int]) -> ApiError:
    return ApiError(422, "unknown_satellite", "unknown satellite", {"unknown": ids})


def run_in_progress() -> ApiError:
    """A manual run while the source's fetch lock is held (A13)."""
    return ApiError(409, "run_in_progress")


def alias_conflict() -> ApiError:
    """An alias with the same key already points at another target (A13)."""
    return ApiError(409, "alias_conflict")


def source_not_runnable() -> ApiError:
    """A source with no importer to run: ``manual``, or ``legacy`` without the bridge configured."""
    return ApiError(409, "source_not_runnable")


# --- D7 errors (contracts/public-api.md, contracts/admin-api.md) ---------------------


def sync_reset() -> ApiError:
    """``400 sync_reset``: the cursor won't decode or is of an old format; sync again with no cursor."""
    return ApiError(400, "sync_reset", "sync cursor reset")


def search_query_invalid() -> ApiError:
    """``422 search_query_invalid``: ``q`` is under 2 or over 64 characters once normalized."""
    return ApiError(422, "search_query_invalid", "search query must be 2-64 characters once normalized")


def merge_self_match(match_ids: list[int]) -> ApiError:
    """A match would face the merge's survivor against itself."""
    return ApiError(409, "merge_self_match", meta={"match_ids": match_ids})


def merge_not_duplicates() -> ApiError:
    """Channels of a different ``kind`` or ``satellite_id`` are other carriages, not duplicates."""
    return ApiError(409, "merge_not_duplicates")


def merge_entity_not_found(ids: list[int]) -> ApiError:
    """An id of the merge is missing, soft-deleted or already merged."""
    return ApiError(404, "merge_entity_not_found", meta={"ids": ids})


def source_retired() -> ApiError:
    """A retired source can't be run or resumed (research R8)."""
    return ApiError(409, "source_retired")


class NotModified(Exception):
    """Raised by the ETag dependency to short-circuit to a 304 with no body."""

    def __init__(self, etag: str) -> None:
        super().__init__(etag)
        self.etag = etag


def validator_headers(etag: str) -> dict[str, str]:
    """The headers every ETag-bearing ``200`` and ``304`` carry (research R4)."""
    return {"ETag": etag, "Cache-Control": "no-cache", "Vary": "Accept-Encoding"}


def _request_id(request: Request) -> str:
    return getattr(request.state, "request_id", "?")


def register_exception_handlers(app: FastAPI) -> None:
    @app.exception_handler(ApiError)
    async def _api_error(request: Request, exc: ApiError) -> JSONResponse:
        logger.info("api_error request_id=%s code=%s", _request_id(request), exc.code)
        return JSONResponse(
            status_code=exc.status_code,
            content=fail(exc.code, exc.message, exc.meta).model_dump(),
            headers=exc.headers or None,
        )

    @app.exception_handler(StarletteHTTPException)
    async def _http_error(request: Request, exc: StarletteHTTPException) -> JSONResponse:
        if exc.status_code == 404:
            return JSONResponse(status_code=404, content=fail("not_found", "route not found").model_dump())
        if exc.status_code == 405:
            return JSONResponse(status_code=405, content=fail("method_not_allowed", "method not allowed").model_dump())
        return JSONResponse(status_code=exc.status_code, content=fail("http_error", str(exc.detail)).model_dump())

    @app.exception_handler(RequestValidationError)
    async def _validation_error(request: Request, exc: RequestValidationError) -> JSONResponse:
        errors = [{"loc": list(err.get("loc", [])), "type": err.get("type", "value_error")} for err in exc.errors()]
        logger.info("validation_error request_id=%s errors=%s", _request_id(request), errors)
        return JSONResponse(
            status_code=422,
            content=fail("validation_error", "invalid request", {"errors": errors}).model_dump(),
        )

    @app.exception_handler(NotModified)
    async def _not_modified(request: Request, exc: NotModified) -> Response:
        # A 304 has no body and no envelope, but repeats the validator headers.
        return Response(status_code=304, headers=validator_headers(exc.etag))

    @app.exception_handler(CachedResponse)
    async def _cached(request: Request, exc: CachedResponse) -> Response:
        # A hit: the stored envelope, with the same validator headers the built response would carry.
        return Response(content=exc.body, media_type="application/json", headers=validator_headers(exc.etag))

    @app.exception_handler(Exception)
    async def _unhandled(request: Request, exc: Exception) -> JSONResponse:
        logger.exception("internal_error request_id=%s", _request_id(request))
        return JSONResponse(status_code=500, content=fail("internal_error", "internal error").model_dump())


class RequestIdMiddleware(BaseHTTPMiddleware):
    async def dispatch(self, request: Request, call_next: RequestResponseEndpoint) -> Response:
        request.state.request_id = uuid.uuid4().hex
        return await call_next(request)
