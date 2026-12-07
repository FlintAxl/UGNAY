from bson import ObjectId
from bson.errors import InvalidId
from fastapi import APIRouter, Depends, Query
from pymongo import ReturnDocument

from ..auth import get_current_user
from ..database import device_tokens, notifications
from ..helpers import api_error, now
from ..models import DeviceTokenDeleteRequest, DeviceTokenRequest

router = APIRouter(prefix="/notifications", tags=["notifications"])


def notification_oid(value: str) -> ObjectId:
    try:
        return ObjectId(value)
    except (InvalidId, TypeError):
        raise api_error(404, "NOT_FOUND", "Notification not found.")


def notification_out(doc: dict) -> dict:
    return {
        "id": str(doc["_id"]),
        "kind": doc["kind"],
        "title": doc["title"],
        "body": doc["body"],
        "contribution_id": str(doc["contribution_id"])
        if doc.get("contribution_id")
        else None,
        "receipt_no": doc.get("receipt_no"),
        "is_read": bool(doc.get("is_read", False)),
        "read_at": doc.get("read_at"),
        "created_at": doc["created_at"],
    }


@router.post("/device-token")
async def register_device_token(
    body: DeviceTokenRequest,
    user: dict = Depends(get_current_user),
):
    t = now()
    await device_tokens.update_one(
        {"token": body.token},
        {
            "$set": {
                "user_id": user["_id"],
                "platform": body.platform,
                "updated_at": t,
            },
            "$setOnInsert": {"created_at": t},
        },
        upsert=True,
    )
    return {"status": "ok"}


@router.delete("/device-token")
async def delete_device_token(
    body: DeviceTokenDeleteRequest,
    user: dict = Depends(get_current_user),
):
    await device_tokens.delete_one({"token": body.token, "user_id": user["_id"]})
    return {"status": "ok"}


@router.get("/unread-count")
async def unread_count(user: dict = Depends(get_current_user)):
    count = await notifications.count_documents(
        {"user_id": user["_id"], "is_read": False}
    )
    return {"unread_count": count}


@router.get("")
async def list_my_notifications(
    limit: int = Query(default=50, ge=1, le=100),
    user: dict = Depends(get_current_user),
):
    cursor = (
        notifications.find({"user_id": user["_id"]})
        .sort("created_at", -1)
        .limit(limit)
    )
    return [notification_out(doc) async for doc in cursor]


@router.post("/read-all")
async def mark_all_read(user: dict = Depends(get_current_user)):
    t = now()
    res = await notifications.update_many(
        {"user_id": user["_id"], "is_read": False},
        {"$set": {"is_read": True, "read_at": t}},
    )
    return {"updated": res.modified_count}


@router.post("/{notification_id}/read")
async def mark_notification_read(
    notification_id: str,
    user: dict = Depends(get_current_user),
):
    oid = notification_oid(notification_id)
    t = now()
    updated = await notifications.find_one_and_update(
        {"_id": oid, "user_id": user["_id"]},
        {"$set": {"is_read": True, "read_at": t}},
        return_document=ReturnDocument.AFTER,
    )
    if not updated:
        raise api_error(404, "NOT_FOUND", "Notification not found.")
    return notification_out(updated)
