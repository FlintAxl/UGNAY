import re
from datetime import datetime, time, timezone
from decimal import Decimal
from typing import Optional

from bson import ObjectId
from bson.errors import InvalidId
from fastapi import APIRouter, Depends, Query
from pymongo import ReturnDocument
from pymongo.errors import DuplicateKeyError

from ..auth import get_current_user, require_role
from ..contributions import (
    CONTRIBUTION_POSTED,
    CONTRIBUTION_STATUSES,
    CONTRIBUTION_VOIDED,
    current_week_ph,
    split_contribution,
    week_bounds_ph,
    week_label,
)
from ..database import contributions, counters, users
from ..helpers import api_error, log_audit, now, to_object_id
from ..models import (
    ContributionCreateRequest,
    ContributionVoidRequest,
    MembershipType,
    Status,
)
from ..pmes_schedule import today_ph
from ..pricing import PH_TZ, d128, dec, money
from ..push import (
    build_contribution_recorded_message,
    build_contribution_voided_message,
    notify_user,
)

router = APIRouter(prefix="/contributions", tags=["contributions"])

finance_staff = require_role("admin", "microfinance", "savings")


def money_str(value) -> str:
    return f"{money(dec(value)):.2f}"


def contribution_oid(value: str) -> ObjectId:
    try:
        return ObjectId(value)
    except (InvalidId, TypeError):
        raise api_error(404, "NOT_FOUND", "Contribution receipt not found.")


async def next_receipt_no(year: int) -> str:
    doc = await counters.find_one_and_update(
        {"_id": f"contribution_{year}"},
        {"$inc": {"seq": 1}},
        upsert=True,
        return_document=ReturnDocument.AFTER,
    )
    return f"CTR-{year}-{doc['seq']:05d}"


def contribution_out(doc: dict) -> dict:
    return {
        "id": str(doc["_id"]),
        "receipt_no": doc["receipt_no"],
        "member_id": str(doc["member_id"]),
        "member_name": doc["member_name"],
        "member_email": doc.get("member_email", ""),
        "amount": money_str(doc["amount"]),
        "share_capital": money_str(doc["share_capital"]),
        "savings": money_str(doc["savings"]),
        "united_tulong": money_str(doc["united_tulong"]),
        "paid_date": doc["paid_date"],
        "paid_at": doc["paid_at"],
        "week_start": doc["week_start"],
        "week_end": doc["week_end"],
        "week_label": doc["week_label"],
        "notes": doc.get("notes"),
        "status": doc["status"],
        "recorded_by": str(doc["recorded_by"]),
        "recorded_by_name": doc["recorded_by_name"],
        "recorded_at": doc["recorded_at"],
        "voided_by": str(doc["voided_by"]) if doc.get("voided_by") else None,
        "voided_by_name": doc.get("voided_by_name"),
        "voided_at": doc.get("voided_at"),
        "void_reason": doc.get("void_reason"),
    }


async def aggregate_member_totals(
    member_ids: list[ObjectId], week_start_key: str
) -> dict[ObjectId, dict]:
    if not member_ids:
        return {}
    pipeline = [
        {"$match": {"member_id": {"$in": member_ids}, "status": CONTRIBUTION_POSTED}},
        {
            "$group": {
                "_id": "$member_id",
                "share_capital_total": {"$sum": "$share_capital"},
                "savings_total": {"$sum": "$savings"},
                "united_tulong_total": {"$sum": "$united_tulong"},
                "total_contributed": {"$sum": "$amount"},
                "payments_count": {"$sum": 1},
                "last_payment_at": {"$max": "$paid_at"},
                "paid_this_week": {
                    "$max": {
                        "$cond": [{"$eq": ["$week_start", week_start_key]}, 1, 0]
                    }
                },
            }
        },
    ]
    by_member: dict[ObjectId, dict] = {}
    async for row in contributions.aggregate(pipeline):
        by_member[row["_id"]] = {
            "share_capital_total": money_str(row.get("share_capital_total") or 0),
            "savings_total": money_str(row.get("savings_total") or 0),
            "united_tulong_total": money_str(row.get("united_tulong_total") or 0),
            "total_contributed": money_str(row.get("total_contributed") or 0),
            "payments_count": int(row.get("payments_count") or 0),
            "last_payment_at": row.get("last_payment_at"),
            "paid_this_week": bool(row.get("paid_this_week")),
        }
    return by_member


def _empty_totals() -> dict:
    return {
        "share_capital_total": "0.00",
        "savings_total": "0.00",
        "united_tulong_total": "0.00",
        "total_contributed": "0.00",
        "payments_count": 0,
        "last_payment_at": None,
        "paid_this_week": False,
    }


# =====================================================================
# Member endpoints (authenticated active users)
# =====================================================================

@router.get("/me/summary")
async def my_contribution_summary(user: dict = Depends(get_current_user)):
    week_start, week_end, week_key = current_week_ph()
    eligible = (
        user.get("status") == Status.ACTIVE
        and user.get("membership_type") == MembershipType.fully_pledged.value
    )
    totals = _empty_totals()
    if eligible:
        agg = await aggregate_member_totals([user["_id"]], week_key)
        totals = agg.get(user["_id"], totals)
    return {
        "eligible": eligible,
        "membership_type": user.get("membership_type"),
        "current_week_start": week_start.isoformat(),
        "current_week_end": week_end.isoformat(),
        "current_week_label": week_label(week_start, week_end),
        **totals,
    }


@router.get("/me")
async def my_contributions(
    limit: int = Query(default=100, ge=1, le=200),
    user: dict = Depends(get_current_user),
):
    cursor = (
        contributions.find({"member_id": user["_id"]})
        .sort([("paid_at", -1), ("recorded_at", -1)])
        .limit(limit)
    )
    return [contribution_out(doc) async for doc in cursor]


@router.get("/me/{contribution_id}")
async def my_contribution_detail(
    contribution_id: str,
    user: dict = Depends(get_current_user),
):
    oid = contribution_oid(contribution_id)
    doc = await contributions.find_one({"_id": oid, "member_id": user["_id"]})
    if not doc:
        raise api_error(404, "NOT_FOUND", "Contribution receipt not found.")
    return contribution_out(doc)


# =====================================================================
# Finance & admin endpoints (admin, microfinance, savings)
# =====================================================================

@router.get("/members")
async def list_eligible_members(
    search: Optional[str] = None,
    staff: dict = Depends(finance_staff),
):
    filt: dict = {
        "status": Status.ACTIVE,
        "membership_type": MembershipType.fully_pledged.value,
    }
    if search and search.strip():
        pattern = re.escape(search.strip())
        filt["$or"] = [
            {"full_name": {"$regex": pattern, "$options": "i"}},
            {"email": {"$regex": pattern, "$options": "i"}},
        ]

    members = [
        m
        async for m in users.find(
            filt, {"_id": 1, "full_name": 1, "email": 1, "role": 1, "membership_type": 1}
        ).sort("full_name", 1)
    ]
    week_start, week_end, week_key = current_week_ph()
    totals_map = await aggregate_member_totals([m["_id"] for m in members], week_key)
    current_label = week_label(week_start, week_end)

    out = []
    for m in members:
        totals = totals_map.get(m["_id"], _empty_totals())
        out.append(
            {
                "id": str(m["_id"]),
                "full_name": m["full_name"],
                "email": m["email"],
                "role": m.get("role", "member"),
                "membership_type": m.get("membership_type"),
                "current_week_label": current_label,
                **totals,
            }
        )
    return out


@router.post("", status_code=201)
async def record_contribution(
    body: ContributionCreateRequest,
    staff: dict = Depends(finance_staff),
):
    member_oid = to_object_id(body.member_id)
    member = await users.find_one({"_id": member_oid})
    if not member:
        raise api_error(404, "NOT_FOUND", "Member not found.")
    if (
        member.get("status") != Status.ACTIVE
        or member.get("membership_type") != MembershipType.fully_pledged.value
    ):
        raise api_error(
            400,
            "MEMBER_NOT_ELIGIBLE",
            "Only active fully pledged members can make weekly contributions.",
        )

    today = today_ph()
    paid_date = body.paid_date or today
    if paid_date > today:
        raise api_error(400, "FUTURE_DATE", "Payment date cannot be in the future.")

    try:
        parts = split_contribution(body.amount)
    except ValueError as exc:
        raise api_error(400, "INVALID_AMOUNT", str(exc))

    week_start, week_end, week_key = week_bounds_ph(paid_date)
    w_label = week_label(week_start, week_end)

    t = now()
    paid_at = (
        t
        if paid_date == today
        else datetime.combine(paid_date, time(12, 0, 0), tzinfo=PH_TZ).astimezone(
            timezone.utc
        )
    )
    notes = body.notes.strip() if body.notes and body.notes.strip() else None

    receipt_no = await next_receipt_no(paid_date.year)
    doc = {
        "receipt_no": receipt_no,
        "member_id": member["_id"],
        "member_name": member["full_name"],
        "member_email": member["email"],
        "amount": d128(parts["amount"]),
        "share_capital": d128(parts["share_capital"]),
        "savings": d128(parts["savings"]),
        "united_tulong": d128(parts["united_tulong"]),
        "paid_date": paid_date.isoformat(),
        "paid_at": paid_at,
        "week_start": week_key,
        "week_end": week_end.isoformat(),
        "week_label": w_label,
        "notes": notes,
        "status": CONTRIBUTION_POSTED,
        "recorded_by": staff["_id"],
        "recorded_by_name": staff["full_name"],
        "recorded_at": t,
        "voided_by": None,
        "voided_by_name": None,
        "voided_at": None,
        "void_reason": None,
    }

    try:
        res = await contributions.insert_one(doc)
    except DuplicateKeyError as exc:
        if "receipt_no" in str(exc):
            receipt_no = await next_receipt_no(paid_date.year)
            doc["receipt_no"] = receipt_no
            try:
                res = await contributions.insert_one(doc)
            except DuplicateKeyError:
                raise api_error(
                    409,
                    "ALREADY_PAID_THIS_WEEK",
                    f"This member already has a posted contribution for {w_label}.",
                )
        else:
            raise api_error(
                409,
                "ALREADY_PAID_THIS_WEEK",
                f"This member already has a posted contribution for {w_label}.",
            )

    doc["_id"] = res.inserted_id
    await log_audit(
        staff["_id"],
        "CONTRIBUTION_RECORDED",
        doc["_id"],
        {
            "receipt_no": receipt_no,
            "member_id": str(member["_id"]),
            "amount": money_str(parts["amount"]),
            "week_start": week_key,
        },
    )
    title, body_text = build_contribution_recorded_message(
        receipt_no=receipt_no,
        amount=money_str(parts["amount"]),
        share_capital=money_str(parts["share_capital"]),
        savings=money_str(parts["savings"]),
        united_tulong=money_str(parts["united_tulong"]),
        week_label=w_label,
    )
    await notify_user(
        member["_id"],
        kind="CONTRIBUTION_RECORDED",
        title=title,
        body=body_text,
        contribution_id=doc["_id"],
        receipt_no=receipt_no,
    )
    return contribution_out(doc)


@router.get("")
async def list_contributions(
    member_id: Optional[str] = None,
    status: Optional[str] = None,
    limit: int = Query(default=100, ge=1, le=200),
    staff: dict = Depends(finance_staff),
):
    filt: dict = {}
    if member_id:
        filt["member_id"] = to_object_id(member_id)
    if status:
        status_upper = status.upper()
        if status_upper not in CONTRIBUTION_STATUSES:
            raise api_error(400, "INVALID_STATUS", "Invalid contribution status.")
        filt["status"] = status_upper

    cursor = (
        contributions.find(filt)
        .sort([("paid_at", -1), ("recorded_at", -1)])
        .limit(limit)
    )
    return [contribution_out(doc) async for doc in cursor]


@router.get("/{contribution_id}")
async def get_contribution(
    contribution_id: str,
    staff: dict = Depends(finance_staff),
):
    oid = contribution_oid(contribution_id)
    doc = await contributions.find_one({"_id": oid})
    if not doc:
        raise api_error(404, "NOT_FOUND", "Contribution receipt not found.")
    return contribution_out(doc)


@router.post("/{contribution_id}/void")
async def void_contribution(
    contribution_id: str,
    body: ContributionVoidRequest,
    staff: dict = Depends(finance_staff),
):
    oid = contribution_oid(contribution_id)
    existing = await contributions.find_one({"_id": oid})
    if not existing:
        raise api_error(404, "NOT_FOUND", "Contribution receipt not found.")
    if existing.get("status") != CONTRIBUTION_POSTED:
        raise api_error(409, "ALREADY_VOIDED", "This contribution receipt is already voided.")

    t = now()
    reason = body.reason.strip()
    updated = await contributions.find_one_and_update(
        {"_id": oid, "status": CONTRIBUTION_POSTED},
        {
            "$set": {
                "status": CONTRIBUTION_VOIDED,
                "voided_by": staff["_id"],
                "voided_by_name": staff["full_name"],
                "voided_at": t,
                "void_reason": reason,
            }
        },
        return_document=ReturnDocument.AFTER,
    )
    if not updated:
        raise api_error(409, "ALREADY_VOIDED", "This contribution receipt is already voided.")

    await log_audit(
        staff["_id"],
        "CONTRIBUTION_VOIDED",
        oid,
        {
            "receipt_no": updated["receipt_no"],
            "member_id": str(updated["member_id"]),
            "reason": reason,
        },
    )
    title, body_text = build_contribution_voided_message(
        receipt_no=updated["receipt_no"],
        amount=money_str(updated["amount"]),
        reason=reason,
    )
    await notify_user(
        updated["member_id"],
        kind="CONTRIBUTION_VOIDED",
        title=title,
        body=body_text,
        contribution_id=oid,
        receipt_no=updated["receipt_no"],
    )
    return contribution_out(updated)
