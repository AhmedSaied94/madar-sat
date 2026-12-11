"""The merge routes A5 and A8 share: ``POST …/merge/preview`` and ``POST …/merge`` (contracts/admin-api.md).

Mounted on the teams and channels routers, which already require ``editor`` (research R6). The
preview locks nothing and writes nothing; its ``ETag`` is the merge's version, which the commit
sends back as ``If-Match``.
"""

from __future__ import annotations

from fastapi import APIRouter, Response

from app.api.admin import _docs
from app.api.admin._common import ETAG_HEADER, Db, Editor, IfMatch, Now, set_etag
from app.api.envelope import Envelope, ok
from app.api.errors import precondition_required
from app.schemas import admin as a
from app.schemas import admin_examples as ex
from app.services.admin import merge as service

_WHAT_MOVES = {
    "team": "matches (either side), external ids (one per source: the survivor's win), competitions, "
    "LiveSoccerTV rows, aliases, follows, unresolved names and pending pushes",
    "channel": "match links (joining the survivor's link on a shared match), the channel-change log, frequency "
    "history, aliases, follows, unresolved names and pending pushes",
}
_AFTER = {
    "team": "The duplicates are deleted",
    "channel": "The duplicates are soft-deleted, so `/v1/channels/sync` reports them as deleted",
}


def add_merge_routes(router: APIRouter, kind: service.Kind) -> None:
    """Register the two routes on ``router`` (prefix ``/admin/api/teams`` or ``/admin/api/channels``)."""

    @router.post(
        "/merge/preview",
        name=f"preview_{kind}_merge",
        response_model=Envelope[a.MergePreview],
        responses={
            200: {
                "description": "What would move, and the merge's version in `ETag`. Conflicts still answer 200",
                **ETAG_HEADER,
                **_docs.ok_example("merge_preview_ok", ex.MERGE_PREVIEW),
            },
            **_docs.AUTHED,
            404: _docs.MERGE_NOT_FOUND,
            409: _docs.MERGE_NOT_DUPLICATES,
            422: _docs.VALIDATION,
        },
        summary=f"Preview merging duplicate {kind}s into a survivor (read-only, locks nothing)",
        description=(
            f"Lists what would move: {_WHAT_MOVES[kind]}. The matches list is capped at 200; `counts` is exact."
        ),
    )
    async def preview_merge(body: a.MergeRequest, response: Response, session: Db) -> Envelope[a.MergePreview]:
        data, etag = await service.preview(session, kind, body)
        set_etag(response, etag)
        return ok(data)

    @router.post(
        "/merge",
        name=f"commit_{kind}_merge",
        response_model=Envelope[a.MergeResult],
        responses={
            200: {"description": "Merged", **_docs.ok_example("merge_ok", ex.MERGE_RESULT)},
            **_docs.AUTHED,
            404: _docs.MERGE_NOT_FOUND,
            409: _docs.MERGE_CONFLICT,
            422: _docs.VALIDATION,
            428: _docs.PRECONDITION_REQUIRED,
        },
        summary=f"Merge duplicate {kind}s into the survivor, with the preview's `ETag` as `If-Match`",
        description=(
            f"One transaction: moves {_WHAT_MOVES[kind]}; adds each duplicate's name as a `manual` alias of the "
            f"survivor; records the merge so the duplicates' public ids answer with the survivor. {_AFTER[kind]}. "
            "The survivor's own fields don't change. One `audit_log` row (`action = merge`), no push. A stale "
            "`If-Match` is `409 edit_conflict` with `meta.stale_ids`: the ids whose version changed, or every id "
            "when the tag is from another preview. Can't be undone from the admin."
        ),
    )
    async def commit_merge(
        body: a.MergeRequest, session: Db, admin: Editor, now: Now, if_match: IfMatch = None
    ) -> Envelope[a.MergeResult]:
        if if_match is None:
            raise precondition_required()
        result = await service.commit(session, admin, kind, body, if_match, now)
        await session.commit()
        return ok(result)
