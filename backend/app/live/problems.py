"""One row and one alert per problem, also across restarts (SD §6.7, research R5).

Opening or closing marks the row inside the caller's transaction and returns the alert to send: its
text and its severity (D7 research R9). The caller sends it after commit, so a rolled-back cycle says
nothing and a retried one says it once.
"""

from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass
from datetime import datetime
from typing import Protocol

from sqlalchemy import update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.adapters.alerts import Severity
from app.db.models import LiveProblem


class SendAlert(Protocol):
    """``send_alert`` as the live code and the dispatcher hold it: every call names its severity (R9)."""

    def __call__(self, text: str, *, severity: Severity) -> bool: ...


@dataclass(frozen=True, slots=True)
class ProblemAlert:
    text: str
    severity: Severity


_OPENED = {
    "format": "تغيّر شكل صفحة {subject}: توقف استخدامه حتى يُصلَح المحلل.",
    "down": "المصدر {subject} متوقف بعد محاولات متتالية فاشلة.",
    "both_down": "كل المصادر المفعّلة متوقفة: المباريات عادت إلى التقدير بالساعة.",
    "disagree": "المصادر مختلفة على نتيجة المباراة {subject}: بقيت النتيجة المقبولة.",
    "stale": "المباراة {subject} بلا قراءة حديثة: عادت إلى التقدير بالساعة.",
    "robots": "تغيّر ملف robots.txt للموقع {subject}: راجع القواعد.",
    "unknown_status": "ظهرت حالة غير معروفة في {subject}: احتُسبت نتيجتها الأعلى وأُهملت حالتها.",
    "stuck": "أُنهيت المباراة {subject} عند الحد الزمني بآخر نتيجة: لم يغلقها أي مصدر.",
    "fulltime": "أُنهيت المباراة {subject} بآخر نتيجة: أعلن مصدر واحد نهايتها ثم انقطعت قراءاتها.",
    "push": "فشل إرسال الإشعارات، أو تجاوزت نسبة الفشل 20%: راجع سجل الإشعارات.",
}
_CLOSED = {
    "format": "عاد {subject} صالحًا.",
    "down": "عاد المصدر {subject} للعمل.",
    "both_down": "عاد مصدر واحد على الأقل للعمل.",
    "disagree": "انتهى الخلاف على نتيجة المباراة {subject}.",
    "stale": "عادت قراءات المباراة {subject}.",
    "robots": "عاد ملف robots.txt للموقع {subject} مطابقًا.",
    "unknown_status": "لم تعد في {subject} حالة غير معروفة.",
    "stuck": "أُغلق تنبيه إنهاء المباراة {subject} عند الحد الزمني.",
    "fulltime": "أُغلق تنبيه إنهاء المباراة {subject} بعد انقطاع قراءاتها.",
    "push": "عاد إرسال الإشعارات إلى معدله الطبيعي.",
}
# Every live score falls back to the clock, or no push goes out: posted at once, with sound. Every other
# problem is a warning, and every recovery goes to the morning digest (R9's table).
_CRITICAL = frozenset({"both_down", "push"})


def _text(templates: dict[str, str], key: str, raw_ref: str | None = None) -> str:
    kind, _, subject = key.partition(":")
    message = templates[kind].format(subject=subject)
    return f"{message}\nالصفحة المحفوظة: {raw_ref}" if raw_ref else message


def _opened(key: str, raw_ref: str | None) -> ProblemAlert:
    kind = key.partition(":")[0]
    severity = Severity.CRITICAL if kind in _CRITICAL else Severity.WARNING
    return ProblemAlert(_text(_OPENED, key, raw_ref), severity)


def open_problem(session: Session, key: str, now: datetime, *, raw_ref: str | None = None) -> ProblemAlert | None:
    """The alert when this opens the problem; ``None`` when it's already open."""
    fresh = session.execute(
        insert(LiveProblem)
        .values(key=key, opened_at=now, raw_ref=raw_ref, alerted_at=now)
        .on_conflict_do_nothing(index_elements=[LiveProblem.key])
        .returning(LiveProblem.key)
    ).first()
    if fresh is None:
        reopened = session.execute(
            update(LiveProblem)
            .where(LiveProblem.key == key, LiveProblem.closed_at.is_not(None))
            .values(opened_at=now, closed_at=None, raw_ref=raw_ref, alerted_at=now, recovered_alerted_at=None)
            .returning(LiveProblem.key)
        ).first()
        if reopened is None:
            return None
    return _opened(key, raw_ref)


def close_problem(session: Session, key: str, now: datetime) -> ProblemAlert | None:
    """The recovery, for the digest, when this closes the problem; ``None`` when it wasn't open."""
    closed = session.execute(
        update(LiveProblem)
        .where(LiveProblem.key == key, LiveProblem.closed_at.is_(None))
        .values(closed_at=now, recovered_alerted_at=now)
        .returning(LiveProblem.key)
    ).first()
    return None if closed is None else ProblemAlert(_text(_CLOSED, key), Severity.INFO)


def sync_problems(
    session: Session,
    *,
    opened: Iterable[str] = (),
    closed: Iterable[str] = (),
    now: datetime,
    raw_ref: str | None = None,
) -> list[ProblemAlert]:
    """Open and close a batch; the alerts to send after commit."""
    alerts = [open_problem(session, key, now, raw_ref=raw_ref) for key in opened]
    alerts += [close_problem(session, key, now) for key in closed]
    return [alert for alert in alerts if alert is not None]
