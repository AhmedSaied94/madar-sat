"""``app.domain.arabic.ar_normalize``: each rule of SD §6.2.4 (FR-021, D7 T008).

The SQL function's twin is checked against the same table in ``tests/api/test_search.py``, which has
a database.
"""

from __future__ import annotations

import pytest

from app.domain.arabic import ar_normalize

# (rule, input, normalized). Shared with the SQL parity test.
RULES: list[tuple[str, str, str]] = [
    ("hamza above", "أحمد", "احمد"),
    ("hamza below", "إسماعيلي", "اسماعيلي"),
    ("madda", "آسيا", "اسيا"),
    ("wasla", "ٱلأهلي", "الاهلي"),
    ("alef maqsura", "مصطفى", "مصطفي"),
    ("ya with hamza", "هانئ", "هاني"),
    ("waw with hamza", "مؤمن", "مومن"),
    ("ta marbuta", "قناة", "قناه"),
    ("fatha, damma, kasra", "الأَهْلِي", "الاهلي"),
    ("tanween and shadda", "مُحَمَّدٌ", "محمد"),
    ("superscript alef", "هٰذا", "هذا"),
    ("tatweel", "الزمـــالك", "الزمالك"),
    ("ASCII punctuation", "beIN-SPORTS.1!", "bein sports 1"),
    ("Arabic punctuation", "الأهلي،الزمالك؛ هل؟", "الاهلي الزمالك هل"),
    ("guillemets and dashes", "«الأهلي» — الزمالك", "الاهلي الزمالك"),
    ("Latin case", "BeIN Sports", "bein sports"),
    ("spaces collapse and trim", "  الأهلي \t  السعودي \n", "الاهلي السعودي"),
    ("LIKE metacharacters", "50%_off\\", "50 off"),
    ("digits stay", "الكأس 1", "الكاس 1"),
]


@pytest.mark.parametrize(("rule", "raw", "expected"), RULES, ids=[rule for rule, _, _ in RULES])
def test_each_rule(rule, raw, expected):
    assert ar_normalize(raw) == expected


@pytest.mark.parametrize("value", [None, "", "   ", "!!!", "ـــ", "َُِ"])
def test_nothing_left_is_empty(value):
    assert ar_normalize(value) == ""


def test_normalizing_twice_changes_nothing():
    for _, raw, _ in RULES:
        once = ar_normalize(raw)
        assert ar_normalize(once) == once
