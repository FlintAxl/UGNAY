"""Run from the backend folder:  python -m pytest -q tests\\test_contributions.py"""
from datetime import date, datetime, timezone
from decimal import Decimal

import pytest

from app.contributions import (
    MAX_WEEKLY_AMOUNT,
    MIN_WEEKLY_AMOUNT,
    split_contribution,
    week_bounds_ph,
    week_label,
)
from app.pricing import PH_TZ


@pytest.mark.parametrize(
    "amount,expected_sc,expected_sav,expected_ut",
    [
        ("100.00", "20.00", "30.00", "50.00"),
        ("150.00", "30.00", "45.00", "75.00"),
        ("200.00", "40.00", "60.00", "100.00"),
        ("250.00", "50.00", "75.00", "125.00"),
        ("300.00", "60.00", "90.00", "150.00"),
        ("100.01", "20.00", "30.00", "50.01"),
        ("123.45", "24.69", "37.04", "61.72"),
    ],
)
def test_split_contribution_valid_amounts(amount, expected_sc, expected_sav, expected_ut):
    result = split_contribution(amount)
    assert result["amount"] == Decimal(amount)
    assert result["share_capital"] == Decimal(expected_sc)
    assert result["savings"] == Decimal(expected_sav)
    assert result["united_tulong"] == Decimal(expected_ut)
    assert (
        result["share_capital"] + result["savings"] + result["united_tulong"]
        == result["amount"]
    )


@pytest.mark.parametrize("amount", ["99.99", "0", "-10.00", "300.01", "500"])
def test_split_contribution_rejects_out_of_range(amount):
    with pytest.raises(ValueError):
        split_contribution(amount)


def test_split_contribution_boundaries():
    assert split_contribution(MIN_WEEKLY_AMOUNT)["amount"] == Decimal("100.00")
    assert split_contribution(MAX_WEEKLY_AMOUNT)["amount"] == Decimal("300.00")


def test_week_bounds_monday_through_sunday():
    # 2026-12-07 is Monday, 2026-12-13 is Sunday
    mon, sun, key = week_bounds_ph(date(2026, 12, 7))
    assert (mon, sun, key) == (date(2026, 12, 7), date(2026, 12, 13), "2026-12-07")

    assert week_bounds_ph(date(2026, 12, 9)) == (mon, sun, key)
    assert week_bounds_ph(date(2026, 12, 13)) == (mon, sun, key)


def test_week_bounds_utc_crossing_ph_midnight():
    # Sunday 2026-12-06 16:30 UTC == Monday 2026-12-07 00:30 Asia/Manila
    dt_utc = datetime(2026, 12, 6, 16, 30, tzinfo=timezone.utc)
    mon, sun, key = week_bounds_ph(dt_utc)
    assert (mon, sun, key) == (date(2026, 12, 7), date(2026, 12, 13), "2026-12-07")

    # Monday 2026-12-07 00:30 PH
    dt_ph = datetime(2026, 12, 7, 0, 30, tzinfo=PH_TZ)
    assert week_bounds_ph(dt_ph) == (mon, sun, key)


def test_week_label_same_and_cross_year():
    assert week_label(date(2026, 12, 7), date(2026, 12, 13)) == "Dec 07 - Dec 13, 2026"
    assert (
        week_label(date(2026, 12, 28), date(2027, 1, 3))
        == "Dec 28, 2026 - Jan 03, 2027"
    )
