"""
Notification storage and optional Firebase Cloud Messaging (FCM) push delivery.

Always persists an in-app notification in MongoDB. When FIREBASE_SERVICE_ACCOUNT_PATH
points to a valid service account JSON, also dispatches an Android/FCM push notification.
"""
import json
import logging
from pathlib import Path
from typing import Optional

from bson import ObjectId
from starlette.concurrency import run_in_threadpool

from .config import settings
from .database import device_tokens, notifications
from .helpers import now

logger = logging.getLogger(__name__)
ANDROID_CHANNEL_ID = "ugnay_contributions"


def build_contribution_recorded_message(
    *,
    receipt_no: str,
    amount: str,
    share_capital: str,
    savings: str,
    united_tulong: str,
    week_label: str,
) -> tuple[str, str]:
    title = "Payment Recorded"
    body = (
        f"₱{amount} posted ({receipt_no}) for {week_label}. "
        f"Share Capital +₱{share_capital}, Savings +₱{savings}, United Tulong +₱{united_tulong}."
    )
    return title, body


def build_contribution_voided_message(
    *,
    receipt_no: str,
    amount: str,
    reason: str,
) -> tuple[str, str]:
    title = "Contribution Receipt Voided"
    body = f"Receipt {receipt_no} (₱{amount}) was voided. Reason: {reason}"
    return title, body


def _ensure_firebase_app() -> bool:
    raw_json = (settings.FIREBASE_SERVICE_ACCOUNT_JSON or "").strip()
    path_str = (settings.FIREBASE_SERVICE_ACCOUNT_PATH or "").strip()

    try:
        import firebase_admin
        from firebase_admin import credentials

        if firebase_admin._apps:
            return True

        if raw_json:
            info = json.loads(raw_json)
            firebase_admin.initialize_app(credentials.Certificate(info))
            return True

        if not path_str:
            return False
        cert_path = Path(path_str)
        if not cert_path.is_file():
            logger.warning("Firebase service account file not found: %s", cert_path)
            return False

        firebase_admin.initialize_app(credentials.Certificate(str(cert_path)))
        return True
    except Exception:
        logger.warning("Failed to initialize Firebase Admin SDK", exc_info=True)
        return False


def _send_multicast_sync(
    *,
    tokens: list[str],
    title: str,
    body: str,
    data: dict[str, str],
) -> list[str]:
    """Send FCM multicast message and return any invalid/unregistered tokens to prune."""
    from firebase_admin import messaging

    message = messaging.MulticastMessage(
        tokens=tokens,
        notification=messaging.Notification(title=title, body=body),
        android=messaging.AndroidConfig(
            priority="high",
            notification=messaging.AndroidNotification(channel_id=ANDROID_CHANNEL_ID),
        ),
        data=data,
    )
    response = messaging.send_each_for_multicast(message)
    stale_tokens: list[str] = []
    for idx, res in enumerate(response.responses):
        if res.success:
            continue
        exc = res.exception
        code = getattr(exc, "code", "") if exc else ""
        if code in ("UNREGISTERED", "SENDER_ID_MISMATCH", "INVALID_ARGUMENT") or (
            exc is not None
            and exc.__class__.__name__ in ("UnregisteredError", "SenderIdMismatchError")
        ):
            stale_tokens.append(tokens[idx])
    return stale_tokens


async def notify_user(
    user_id: ObjectId,
    *,
    kind: str,
    title: str,
    body: str,
    contribution_id: Optional[ObjectId] = None,
    receipt_no: Optional[str] = None,
) -> dict:
    doc = {
        "user_id": user_id,
        "kind": kind,
        "title": title,
        "body": body,
        "contribution_id": contribution_id,
        "receipt_no": receipt_no,
        "is_read": False,
        "read_at": None,
        "created_at": now(),
    }
    res = await notifications.insert_one(doc)
    doc["_id"] = res.inserted_id

    try:
        tokens = [
            row["token"]
            async for row in device_tokens.find({"user_id": user_id}, {"token": 1})
            if row.get("token")
        ]
        if tokens and _ensure_firebase_app():
            stale = await run_in_threadpool(
                _send_multicast_sync,
                tokens=tokens,
                title=title,
                body=body,
                data={
                    "kind": kind,
                    "notification_id": str(doc["_id"]),
                    "contribution_id": str(contribution_id) if contribution_id else "",
                    "receipt_no": receipt_no or "",
                },
            )
            if stale:
                await device_tokens.delete_many({"token": {"$in": stale}})
    except Exception:
        logger.warning("Failed to dispatch FCM push notification", exc_info=True)

    return doc
