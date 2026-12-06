"""
Pure business rules for weekly member contributions (no database, no web framework).

Rules:
- Weekly payment range: ₱100.00 to ₱300.00 (rounded half-up to centavos).
- Split: 20% Share Capital, 30% Savings, 50% United Tulong.
- Calendar week runs Monday to Sunday in Philippine time (Asia/Manila).
"""
from datetime import date, datetime, timedelta
from decimal import Decimal

from .pmes_schedule import today_ph
from .pricing import dec, money, to_ph_date

MIN_WEEKLY_AMOUNT = Decimal("100.00")
MAX_WEEKLY_AMOUNT = Decimal("300.00")

SHARE_CAPITAL_RATE = Decimal("0.20")
SAVINGS_RATE = Decimal("0.30")
UNITED_TULONG_RATE = Decimal("0.50")

CONTRIBUTION_POSTED = "POSTED"
CONTRIBUTION_VOIDED = "VOIDED"
CONTRIBUTION_STATUSES = {CONTRIBUTION_POSTED, CONTRIBUTION_VOIDED}


def split_contribution(amount) -> dict[str, Decimal]:
    """Validate weekly contribution amount and split 20% / 30% / 50%."""
    total = money(dec(amount))
    if total < MIN_WEEKLY_AMOUNT or total > MAX_WEEKLY_AMOUNT:
        raise ValueError(
            f"Weekly contribution must be between ₱{MIN_WEEKLY_AMOUNT:.2f} and ₱{MAX_WEEKLY_AMOUNT:.2f}."
        )
    share_capital = money(total * SHARE_CAPITAL_RATE)
    savings = money(total * SAVINGS_RATE)
    # Assign remainder to United Tulong so the three parts always sum exactly to total.
    united_tulong = total - share_capital - savings
    return {
        "amount": total,
        "share_capital": share_capital,
        "savings": savings,
        "united_tulong": united_tulong,
    }


def week_bounds_ph(value: date | datetime) -> tuple[date, date, str]:
    """Return (monday_date, sunday_date, week_key_iso) for the Philippine calendar week."""
    day = to_ph_date(value) if isinstance(value, datetime) else value
    week_start = day - timedelta(days=day.weekday())
    week_end = week_start + timedelta(days=6)
    return week_start, week_end, week_start.isoformat()


def week_label(week_start: date, week_end: date) -> str:
    """Human-readable label for a Monday–Sunday week range."""
    if week_start.year == week_end.year:
        return f"{week_start.strftime('%b %d')} - {week_end.strftime('%b %d, %Y')}"
    return f"{week_start.strftime('%b %d, %Y')} - {week_end.strftime('%b %d, %Y')}"


def current_week_ph(as_of: datetime | None = None) -> tuple[date, date, str]:
    """Return (monday_date, sunday_date, week_key_iso) for today (or `as_of`) in Manila."""
    day = to_ph_date(as_of) if as_of is not None else today_ph()
    return week_bounds_ph(day)
