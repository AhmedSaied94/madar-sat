"""``GET /v1/search``: teams, competitions, channels, commentators and satellites in one call (S14).

contracts/public-api.md, research R3. The tag and the response cache key on the normalized ``q`` and
the ``types`` set, so «الأهلي» and «الاهلي» are one entry.
"""

from __future__ import annotations

from typing import Annotated, Any

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import ETag
from app.api.envelope import Envelope, ok
from app.api.errors import search_query_invalid
from app.api.public._query import query_error
from app.db.session import get_session
from app.schemas import NoNul
from app.schemas import public as s
from app.services import search as search_service

router = APIRouter(prefix="/v1/search", tags=["search"])

SEARCH_DATASETS = ("teams", "competitions", "channels", "commentators", "satellites")

_INVALID_EXAMPLE = {
    "success": False,
    "data": None,
    "error": {"code": "search_query_invalid", "message": "search query must be 2-64 characters once normalized"},
    "meta": {},
}
_BAD_TYPES_EXAMPLE = {
    "success": False,
    "data": None,
    "error": {"code": "validation_error", "message": "invalid request"},
    "meta": {"errors": [{"loc": ["query", "types"], "type": "enum"}]},
}
RESPONSES: dict[int | str, Any] = {
    422: {
        "description": (
            "`422 search_query_invalid` when `q` is under 2 or over 64 characters once normalized (empty, "
            "spaces or punctuation only) or over 256 as typed; `422 validation_error` for a missing `q`, an "
            "unknown or empty `types`, or a `limit` outside 1–20 (over 5 needs `types`)"
        ),
        "content": {
            "application/json": {
                "examples": {
                    "search_query_invalid": {"value": _INVALID_EXAMPLE},
                    "validation_error": {"value": _BAD_TYPES_EXAMPLE},
                }
            }
        },
    },
    429: {"description": "`429 rate_limited` with `Retry-After` and `meta.retry_after_s`"},
}


@router.get(
    "",
    response_model=Envelope[s.SearchResults],
    responses=RESPONSES,
    summary="S14: search every kind of entity, Arabic letter variants included",
    dependencies=[Depends(ETag("search", SEARCH_DATASETS, query=search_service.cache_query))],
)
async def search(
    # Length and emptiness are checked once normalized, and an over-long raw text too, all as
    # `search_query_invalid`; no `pattern=`, so the NUL guard stays out of the published schema (B1-R2-1).
    q: Annotated[str, Query(description="2–64 characters once normalized (tashkeel and tatweel don't count)"), NoNul],
    types: Annotated[
        str | None,
        Query(
            max_length=80,
            description="Comma list of `team, competition, channel, commentator, satellite`; all when absent.",
        ),
    ] = None,
    limit: Annotated[
        int,
        Query(
            ge=1,
            le=s.SEARCH_LIMIT_MAX,
            description="Hits per type: 5 by default, at most 5 without `types`, at most 20 with it.",
        ),
    ] = s.SEARCH_LIMIT_DEFAULT,
    session: AsyncSession = Depends(get_session),
) -> Envelope[s.SearchResults]:
    try:
        wanted = search_service.parse_types(types)
    except ValueError:
        raise query_error("types", "enum", "unknown search type") from None
    if wanted is None and limit > s.SEARCH_LIMIT_DEFAULT:
        raise query_error("limit", "less_than_equal", "limit over 5 needs types")
    try:
        results = await search_service.search(session, q, types=wanted, limit=limit)
    except search_service.InvalidQuery:
        raise search_query_invalid() from None
    return ok(results)
