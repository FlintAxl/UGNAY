"""Run from the backend folder:  python -m pytest -q"""
from datetime import date

import pytest

from app.announcement_rules import (
    ANNOUNCEMENT_ACTIVE,
    ANNOUNCEMENT_EXPIRED,
    announcement_status,
    is_announcement_active,
    parse_expires_at,
    validate_expires_at,
)


def test_none_and_blank_expires_at_stay_active():
    today = date(2026, 11, 23)
    assert parse_expires_at(None) is None
    assert parse_expires_at("   ") is None
    assert validate_expires_at(None, today=today) is None
    assert validate_expires_at("", today=today) is None
    assert is_announcement_active(None, today=today) is True
    assert announcement_status(None, today=today) == ANNOUNCEMENT_ACTIVE


def test_today_is_valid_and_active():
    today = date(2026, 11, 23)
    assert validate_expires_at("2026-11-23", today=today) == "2026-11-23"
    assert is_announcement_active("2026-11-23", today=today) is True
    assert announcement_status("2026-11-23", today=today) == ANNOUNCEMENT_ACTIVE


def test_future_date_is_valid_and_active():
    today = date(2026, 11, 23)
    assert validate_expires_at("2026-12-01", today=today) == "2026-12-01"
    assert is_announcement_active("2026-12-01", today=today) is True
    assert announcement_status("2026-12-01", today=today) == ANNOUNCEMENT_ACTIVE


def test_past_date_is_expired_and_rejected_unless_unchanged():
    today = date(2026, 11, 23)
    assert is_announcement_active("2026-11-22", today=today) is False
    assert announcement_status("2026-11-22", today=today) == ANNOUNCEMENT_EXPIRED

    with pytest.raises(ValueError, match="past"):
        validate_expires_at("2026-11-22", today=today)

    # Editing title/body while keeping existing expired date is allowed.
    assert (
        validate_expires_at("2026-11-22", today=today, allow_unchanged="2026-11-22")
        == "2026-11-22"
    )

    # Changing to another past date is still rejected.
    with pytest.raises(ValueError, match="past"):
        validate_expires_at("2026-11-21", today=today, allow_unchanged="2026-11-22")


def test_invalid_date_strings_raise_value_error():
    today = date(2026, 11, 23)
    for bad in ("2026-99-99", "tomorrow", "20261123", "2026-1-5"):
        with pytest.raises(ValueError):
            validate_expires_at(bad, today=today)
