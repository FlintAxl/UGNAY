"""Pure helpers for sanitizing ID OCR payloads and checking applicant name matches."""
import json
import re
import unicodedata
from typing import Optional

OCR_MATCH = "MATCH"
OCR_PARTIAL = "PARTIAL"
OCR_MISMATCH = "MISMATCH"
OCR_UNAVAILABLE = "UNAVAILABLE"

_SUFFIXES = {"JR", "SR", "II", "III", "IV"}

_MAX_ID_TYPE_LEN = 80
_MAX_NAME_LEN = 160
_MAX_ADDRESS_LEN = 400
_MAX_RAW_TEXT_LEN = 2500


def _clean_text(value: object, max_len: int) -> Optional[str]:
    if not isinstance(value, str):
        return None
    trimmed = value.strip()
    if not trimmed:
        return None
    return trimmed[:max_len]


def _normalize_tokens(text: str, *, drop_suffixes: bool = False) -> list[str]:
    """Normalize Unicode accents (e.g. Ñ -> N), uppercase, and extract tokens."""
    normalized = unicodedata.normalize("NFKD", text)
    ascii_only = "".join(ch for ch in normalized if not unicodedata.combining(ch))
    upper = ascii_only.upper()
    cleaned = re.sub(r"[^A-Z0-9]+", " ", upper)
    tokens = [
        tok
        for tok in cleaned.split()
        if len(tok) >= 2 and any(ch.isalpha() for ch in tok)
    ]
    if drop_suffixes:
        filtered = [tok for tok in tokens if tok not in _SUFFIXES]
        if filtered:
            return filtered
    return tokens


def _levenshtein_le_one(a: str, b: str) -> bool:
    """Return True if Levenshtein edit distance between a and b is <= 1."""
    if a == b:
        return True
    la, lb = len(a), len(b)
    if abs(la - lb) > 1:
        return False
    if la == lb:
        diffs = sum(1 for ca, cb in zip(a, b) if ca != cb)
        return diffs <= 1
    if la > lb:
        a, b = b, a
        la, lb = lb, la
    i = j = 0
    edits = 0
    while i < la and j < lb:
        if a[i] == b[j]:
            i += 1
            j += 1
        else:
            edits += 1
            if edits > 1:
                return False
            j += 1
    return True


def _token_matches(token: str, pool: set[str]) -> bool:
    if token in pool:
        return True
    if len(token) < 4:
        return False
    tlen = len(token)
    for cand in pool:
        if abs(len(cand) - tlen) <= 1 and _levenshtein_le_one(token, cand):
            return True
    return False


def evaluate_name_match(
    submitted_full_name: str,
    extracted_name: Optional[str],
    raw_text: Optional[str],
) -> tuple[str, float]:
    """Compare submitted_full_name against OCR extracted_name / raw_text."""
    submitted_tokens = _normalize_tokens(submitted_full_name, drop_suffixes=True)
    extracted_pool = set(_normalize_tokens(extracted_name or ""))
    raw_pool = set(_normalize_tokens(raw_text or ""))

    if not submitted_tokens or (not extracted_pool and not raw_pool):
        return (OCR_UNAVAILABLE, 0.0)

    best_ratio = -1.0
    best_first_last = False
    best_matched = 0

    for pool in (extracted_pool, raw_pool):
        if not pool:
            continue
        matched_flags = [_token_matches(tok, pool) for tok in submitted_tokens]
        matched_count = sum(1 for flag in matched_flags if flag)
        ratio = matched_count / len(submitted_tokens)
        first_and_last = (
            len(submitted_tokens) >= 2 and matched_flags[0] and matched_flags[-1]
        )
        if (ratio, first_and_last) > (best_ratio, best_first_last):
            best_ratio = ratio
            best_first_last = first_and_last
            best_matched = matched_count

    if best_ratio >= 0.8 or (
        len(submitted_tokens) >= 2 and best_first_last and best_matched >= 2
    ):
        status = OCR_MATCH
    elif best_matched >= 1:
        status = OCR_PARTIAL
    else:
        status = OCR_MISMATCH

    return (status, round(best_ratio, 2))


def parse_and_build_id_ocr(
    ocr_data_raw: Optional[str],
    submitted_full_name: str,
) -> Optional[dict]:
    """Parse client-submitted OCR JSON, cap lengths, and attach name-match score."""
    if not ocr_data_raw or not ocr_data_raw.strip():
        return None
    try:
        parsed = json.loads(ocr_data_raw)
    except (json.JSONDecodeError, TypeError, ValueError):
        return None
    if not isinstance(parsed, dict):
        return None

    detected_id_type = _clean_text(parsed.get("detected_id_type"), _MAX_ID_TYPE_LEN)
    extracted_name = _clean_text(parsed.get("extracted_name"), _MAX_NAME_LEN)
    extracted_address = _clean_text(parsed.get("extracted_address"), _MAX_ADDRESS_LEN)
    raw_text = _clean_text(parsed.get("raw_text"), _MAX_RAW_TEXT_LEN)

    status, score = evaluate_name_match(
        submitted_full_name,
        extracted_name,
        raw_text,
    )

    return {
        "detected_id_type": detected_id_type,
        "extracted_name": extracted_name,
        "extracted_address": extracted_address,
        "raw_text": raw_text,
        "name_match_status": status,
        "name_match_score": score,
    }
