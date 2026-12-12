"""The source CLI: retire-source and unretire-source (T014, research R8, contracts/bridge-and-alerts.md)."""

from __future__ import annotations

from contextlib import contextmanager
from datetime import UTC

import pytest
from sqlalchemy import select

from app import cli
from app.db.models import AuditLog, DatasetVersion, Source


@pytest.fixture
def run(monkeypatch, sync_session):
    """``run(argv)`` runs the CLI against the test transaction."""

    @contextmanager
    def _session():
        yield sync_session

    monkeypatch.setattr(cli, "SyncSession", _session)
    return cli.main


def _source(sync_session, name: str = "legacy") -> Source:
    source = sync_session.get(Source, name, populate_existing=True)
    assert source is not None
    return source


def _audits(sync_session) -> list[AuditLog]:
    return list(
        sync_session.scalars(
            select(AuditLog)
            .where(AuditLog.entity == "source", AuditLog.diff["name"].astext == "legacy")
            .order_by(AuditLog.id)
            .execution_options(populate_existing=True)
        ).all()
    )


def _version(sync_session) -> int:
    return int(sync_session.scalar(select(DatasetVersion.version).where(DatasetVersion.name == "sources")))


def test_retire_source_sets_retired_at_audits_and_bumps(run, sync_session, capsys):
    before = _version(sync_session)

    assert run(["retire-source", "legacy"]) == 0

    source = _source(sync_session)
    assert source.retired_at is not None
    [audit] = _audits(sync_session)
    assert (audit.admin_user_id, audit.source, audit.entity_id, audit.action) == (None, None, None, "update")
    assert audit.diff == {"name": "legacy", "retired_at": [None, source.retired_at.astimezone(UTC).isoformat()]}
    assert _version(sync_session) == before + 1
    out = capsys.readouterr().out
    # The beat skip is B2's schedule_fetch (T049), and A13's run and resume answer 409 source_retired (B1-R1-11).
    assert out.startswith("retired legacy at ")
    assert out.endswith("; its beat slots skip it, and A13's run and resume are refused\n")


def test_retiring_a_retired_source_is_a_no_op(run, sync_session, capsys):
    assert run(["retire-source", "legacy"]) == 0
    first = _source(sync_session).retired_at
    version = _version(sync_session)
    capsys.readouterr()

    assert run(["retire-source", "legacy"]) == 0

    assert _source(sync_session).retired_at == first
    assert len(_audits(sync_session)) == 1
    assert _version(sync_session) == version
    assert "already retired" in capsys.readouterr().out


def test_unretire_source_clears_it_audits_and_bumps(run, sync_session, capsys):
    assert run(["retire-source", "legacy"]) == 0
    retired_at = _source(sync_session).retired_at
    version = _version(sync_session)
    capsys.readouterr()

    assert run(["unretire-source", "legacy"]) == 0

    assert _source(sync_session).retired_at is None
    audits = _audits(sync_session)
    assert len(audits) == 2
    assert audits[-1].diff == {"name": "legacy", "retired_at": [retired_at.astimezone(UTC).isoformat(), None]}
    assert _version(sync_session) == version + 1
    assert capsys.readouterr().out == "unretired legacy; its beat slots run it again unless it is paused\n"


def test_unretiring_an_active_source_is_a_no_op(run, sync_session, capsys):
    version = _version(sync_session)

    assert run(["unretire-source", "ysscores"]) == 0

    assert _source(sync_session, "ysscores").retired_at is None
    assert _audits(sync_session) == []
    assert _version(sync_session) == version
    assert "not retired" in capsys.readouterr().out


@pytest.mark.parametrize("command", ["retire-source", "unretire-source"])
def test_an_unknown_source_exits_non_zero_and_writes_nothing(run, sync_session, capsys, command):
    version = _version(sync_session)

    assert run([command, "no_such_source"]) != 0

    assert _audits(sync_session) == []
    assert _version(sync_session) == version
    assert "no_such_source" in capsys.readouterr().err


def test_the_name_is_required(run):
    with pytest.raises(SystemExit):
        run(["retire-source"])
