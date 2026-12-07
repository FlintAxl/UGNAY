import json

from app.id_ocr import (
    OCR_MATCH,
    OCR_MISMATCH,
    OCR_PARTIAL,
    OCR_UNAVAILABLE,
    evaluate_name_match,
    parse_and_build_id_ocr,
)


def test_none_blank_and_invalid_json_return_none():
    assert parse_and_build_id_ocr(None, "Juan Dela Cruz") is None
    assert parse_and_build_id_ocr("   ", "Juan Dela Cruz") is None
    assert parse_and_build_id_ocr("{not valid json", "Juan Dela Cruz") is None
    assert parse_and_build_id_ocr("[]", "Juan Dela Cruz") is None


def test_exact_name_match():
    payload = json.dumps(
        {
            "detected_id_type": "Philippine National ID (PhilSys)",
            "extracted_name": "Juan Santos Dela Cruz",
            "extracted_address": "Brgy. Poblacion, Iloilo City",
            "raw_text": "PHILIPPINE IDENTIFICATION CARD\nDELA CRUZ\nJUAN\nSANTOS",
        }
    )
    res = parse_and_build_id_ocr(payload, "Juan Santos Dela Cruz")
    assert res is not None
    assert res["name_match_status"] == OCR_MATCH
    assert res["name_match_score"] == 1.0


def test_first_and_last_match_without_middle_name():
    status, score = evaluate_name_match(
        "Juan Santos Dela Cruz",
        "Juan Dela Cruz",
        "DELA CRUZ, JUAN",
    )
    # 3 of 4 tokens matched (75%), first & last matched -> MATCH
    assert status == OCR_MATCH
    assert score == 0.75


def test_filipino_accented_characters_match():
    status, score = evaluate_name_match(
        "Nino De La Cruz",
        "NIÑO DE LA CRUZ",
        "REPUBLIC OF THE PHILIPPINES\nNIÑO DE LA CRUZ",
    )
    assert status == OCR_MATCH
    assert score == 1.0


def test_single_character_ocr_typo_matches():
    status, score = evaluate_name_match(
        "Juan Dela Cruz",
        "JUAN DELA CRVZ",
        "JUAN DELA CRVZ",
    )
    assert status == OCR_MATCH
    assert score == 1.0


def test_matches_from_raw_text_when_extracted_name_missing():
    payload = json.dumps(
        {
            "detected_id_type": "LTO Driver's License",
            "extracted_name": None,
            "extracted_address": None,
            "raw_text": "DRIVER'S LICENSE\nDELA CRUZ, MARIA CLARA",
        }
    )
    res = parse_and_build_id_ocr(payload, "Maria Clara Dela Cruz")
    assert res is not None
    assert res["name_match_status"] == OCR_MATCH
    assert res["name_match_score"] == 1.0


def test_partial_match_when_only_surname_matches():
    status, score = evaluate_name_match(
        "Roberto Reyes",
        "Elena Reyes",
        "REYES, ELENA",
    )
    assert status == OCR_PARTIAL
    assert score == 0.5


def test_complete_mismatch():
    status, score = evaluate_name_match(
        "Juan Dela Cruz",
        "Pedro Santos",
        "PEDRO SANTOS\nMANILA",
    )
    assert status == OCR_MISMATCH
    assert score == 0.0


def test_empty_ocr_text_unavailable():
    status, score = evaluate_name_match("Juan Dela Cruz", "", "   ")
    assert status == OCR_UNAVAILABLE
    assert score == 0.0


def test_oversized_fields_are_capped():
    payload = json.dumps(
        {
            "detected_id_type": "A" * 200,
            "extracted_name": "B" * 300,
            "extracted_address": "C" * 700,
            "raw_text": "D" * 5000,
        }
    )
    res = parse_and_build_id_ocr(payload, "Juan Dela Cruz")
    assert res is not None
    assert len(res["detected_id_type"]) == 80
    assert len(res["extracted_name"]) == 160
    assert len(res["extracted_address"]) == 400
    assert len(res["raw_text"]) == 2500
