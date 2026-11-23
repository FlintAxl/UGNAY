from typing import Optional

from bson import ObjectId
from bson.errors import InvalidId
from fastapi import APIRouter, Depends, Query

from ..announcement_rules import (
    ANNOUNCEMENT_ACTIVE,
    ANNOUNCEMENT_EXPIRED,
    ANNOUNCEMENT_STATUSES,
    announcement_status,
    validate_expires_at,
)
from ..auth import require_role
from ..database import announcements
from ..helpers import api_error, log_audit, now
from ..models import AnnouncementUpsertRequest
from ..pmes_schedule import today_ph

public_router = APIRouter(prefix="/announcements", tags=["announcements"])
admin_router = APIRouter(prefix="/admin/announcements", tags=["admin-announcements"])


def announcement_oid(value: str) -> ObjectId:
    try:
        return ObjectId(value)
    except (InvalidId, TypeError):
        raise api_error(404, "ANNOUNCEMENT_NOT_FOUND", "Announcement not found.")


def announcement_out(doc: dict) -> dict:
    return {
        "id": str(doc["_id"]),
        "title": doc["title"],
        "body": doc["body"],
        "expires_at": doc.get("expires_at"),
        "status": announcement_status(doc.get("expires_at")),
        "created_by_name": doc.get("created_by_name", ""),
        "created_at": doc.get("created_at"),
        "updated_at": doc.get("updated_at"),
    }


def active_query() -> dict:
    today_iso = today_ph().isoformat()
    return {"$or": [{"expires_at": None}, {"expires_at": {"$gte": today_iso}}]}


def _clean_text(payload: AnnouncementUpsertRequest) -> tuple[str, str]:
    title = payload.title.strip()
    if not title:
        raise api_error(400, "VALIDATION_ERROR", "Announcement title cannot be empty.")
    body = payload.body.strip()
    if not body:
        raise api_error(400, "VALIDATION_ERROR", "Announcement body cannot be empty.")
    return title, body


# =====================================================================
# Public endpoints (landing screen)
# =====================================================================

@public_router.get("")
async def list_public_announcements(
    limit: Optional[int] = Query(default=None, ge=1, le=100),
):
    cursor = announcements.find(active_query()).sort("created_at", -1)
    if limit is not None:
        cursor = cursor.limit(limit)
    docs = [doc async for doc in cursor]
    return [announcement_out(doc) for doc in docs]


@public_router.get("/{announcement_id}")
async def get_public_announcement(announcement_id: str):
    oid = announcement_oid(announcement_id)
    doc = await announcements.find_one({"_id": oid, **active_query()})
    if not doc:
        raise api_error(404, "ANNOUNCEMENT_NOT_FOUND", "Announcement not found.")
    return announcement_out(doc)


# =====================================================================
# Admin endpoints
# =====================================================================

@admin_router.get("")
async def list_admin_announcements(
    status: Optional[str] = None,
    user: dict = Depends(require_role("admin")),
):
    if status is not None:
        if status not in ANNOUNCEMENT_STATUSES:
            raise api_error(400, "INVALID_STATUS", "Status must be ACTIVE or EXPIRED.")
        if status == ANNOUNCEMENT_ACTIVE:
            query = active_query()
        else:
            query = {"expires_at": {"$ne": None, "$lt": today_ph().isoformat()}}
    else:
        query = {}

    docs = [doc async for doc in announcements.find(query).sort("created_at", -1)]
    return [announcement_out(doc) for doc in docs]


@admin_router.post("", status_code=201)
async def create_announcement(
    payload: AnnouncementUpsertRequest,
    user: dict = Depends(require_role("admin")),
):
    title, body = _clean_text(payload)
    try:
        expires_at = validate_expires_at(payload.expires_at)
    except ValueError as exc:
        raise api_error(400, "INVALID_EXPIRY", str(exc))

    t = now()
    doc = {
        "title": title,
        "body": body,
        "expires_at": expires_at,
        "created_by": user["_id"],
        "created_by_name": user.get("full_name") or "Admin",
        "created_at": t,
        "updated_at": t,
    }
    res = await announcements.insert_one(doc)
    doc["_id"] = res.inserted_id
    await log_audit(
        user["_id"],
        "ANNOUNCEMENT_CREATED",
        target_id=res.inserted_id,
        details={"title": title, "expires_at": expires_at},
    )
    return announcement_out(doc)


@admin_router.put("/{announcement_id}")
async def update_announcement(
    announcement_id: str,
    payload: AnnouncementUpsertRequest,
    user: dict = Depends(require_role("admin")),
):
    oid = announcement_oid(announcement_id)
    existing = await announcements.find_one({"_id": oid})
    if not existing:
        raise api_error(404, "ANNOUNCEMENT_NOT_FOUND", "Announcement not found.")

    title, body = _clean_text(payload)
    try:
        expires_at = validate_expires_at(
            payload.expires_at,
            allow_unchanged=existing.get("expires_at"),
        )
    except ValueError as exc:
        raise api_error(400, "INVALID_EXPIRY", str(exc))

    t = now()
    updates = {
        "title": title,
        "body": body,
        "expires_at": expires_at,
        "updated_at": t,
    }
    await announcements.update_one({"_id": oid}, {"$set": updates})
    existing.update(updates)
    await log_audit(
        user["_id"],
        "ANNOUNCEMENT_UPDATED",
        target_id=oid,
        details={"title": title, "expires_at": expires_at},
    )
    return announcement_out(existing)


@admin_router.delete("/{announcement_id}")
async def delete_announcement(
    announcement_id: str,
    user: dict = Depends(require_role("admin")),
):
    oid = announcement_oid(announcement_id)
    existing = await announcements.find_one({"_id": oid})
    if not existing:
        raise api_error(404, "ANNOUNCEMENT_NOT_FOUND", "Announcement not found.")

    await announcements.delete_one({"_id": oid})
    await log_audit(
        user["_id"],
        "ANNOUNCEMENT_DELETED",
        target_id=oid,
        details={"title": existing.get("title")},
    )
    return {"message": "Announcement deleted."}
