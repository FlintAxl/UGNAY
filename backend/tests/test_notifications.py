"""Run from the backend folder:  python -m pytest -q tests\\test_notifications.py"""
from app.config import settings
from app.push import (
    _ensure_firebase_app,
    build_contribution_recorded_message,
    build_contribution_voided_message,
)


def test_build_contribution_recorded_message():
    title, body = build_contribution_recorded_message(
        receipt_no="CTR-2026-00001",
        amount="100.00",
        share_capital="20.00",
        savings="30.00",
        united_tulong="50.00",
        week_label="Dec 07 - Dec 13, 2026",
    )
    assert title == "Payment Recorded"
    assert "₱100.00" in body
    assert "CTR-2026-00001" in body
    assert "Share Capital +₱20.00" in body
    assert "Savings +₱30.00" in body
    assert "United Tulong +₱50.00" in body


def test_build_contribution_voided_message():
    title, body = build_contribution_voided_message(
        receipt_no="CTR-2026-00002",
        amount="200.00",
        reason="Wrong member selected",
    )
    assert title == "Contribution Receipt Voided"
    assert "CTR-2026-00002" in body
    assert "₱200.00" in body
    assert "Wrong member selected" in body


def test_ensure_firebase_app_returns_false_when_unconfigured(monkeypatch, tmp_path):
    monkeypatch.setattr(settings, "FIREBASE_SERVICE_ACCOUNT_PATH", "")
    assert _ensure_firebase_app() is False

    missing = tmp_path / "does-not-exist.json"
    monkeypatch.setattr(settings, "FIREBASE_SERVICE_ACCOUNT_PATH", str(missing))
    assert _ensure_firebase_app() is False
