"""Pure announcement visibility and expiration rules (no database)."""
from datetime import date, datetime
from typing import Optional

from .pmes_schedule import today_ph

ANNOUNCEMENT_ACTIVE = "ACTIVE"
ANNOUNCEMENT_EXPIRED = "EXPIRED"
ANNOUNCEMENT_STATUSES = {ANNOUNCEMENT_ACTIVE, ANNOUNCEMENT_EXPIRED}


def parse_expires_at(value: str | date | None) -> Optional[date]:
    """Parse an optional YYYY-MM-DD expiration date, returning None when blank."""
    if value is None:
        return None
    if isinstance(value, datetime):
        return value.date()
    if isinstance(value, date):
        return value
    raw = value.strip()
    if not raw:
        return None
    if len(raw) != 10:
        raise ValueError("Expiration date must be in YYYY-MM-DD format.")
    try:
        return date.fromisoformat(raw)
    except ValueError as exc:
        raise ValueError("Expiration date must be in YYYY-MM-DD format.") from exc


def validate_expires_at(
    value: str | date | None,
    today: date | None = None,
    allow_unchanged: str | None = None,
) -> Optional[str]:
    """Validate optional expiration date; reject past dates unless kept unchanged."""
    parsed = parse_expires_at(value)
    if parsed is None:
        return None
    iso = parsed.isoformat()
    if allow_unchanged is not None and iso == allow_unchanged:
        return iso
    if parsed < (today or today_ph()):
        raise ValueError("Expiration date cannot be in the past.")
    return iso


def is_announcement_active(
    expires_at: str | None,
    today: date | None = None,
) -> bool:
    """Announcements stay visible through expires_at and hide the following day."""
    if not expires_at:
        return True
    return expires_at >= (today or today_ph()).isoformat()


def announcement_status(
    expires_at: str | None,
    today: date | None = None,
) -> str:
    """Return ACTIVE or EXPIRED based on expires_at against today in Asia/Manila."""
    return ANNOUNCEMENT_ACTIVE if is_announcement_active(expires_at, today=today) else ANNOUNCEMENT_EXPIRED
