import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class IdOcrResult {
  final String? detectedIdType;
  final String? fullName;
  final String? address;
  final String rawText;

  const IdOcrResult({
    this.detectedIdType,
    this.fullName,
    this.address,
    required this.rawText,
  });

  bool get hasAnyText => rawText.trim().isNotEmpty;

  bool get hasExtractedFields =>
      (fullName != null && fullName!.trim().isNotEmpty) ||
      (address != null && address!.trim().isNotEmpty);

  Map<String, dynamic> toPayloadJson() => {
    'detected_id_type': detectedIdType,
    'extracted_name': fullName,
    'extracted_address': address,
    'raw_text': rawText,
  };
}

/// Runs on-device ML Kit text recognition on an ID photo file.
/// Returns `null` on unsupported platforms or when OCR fails.
Future<IdOcrResult?> scanIdImageFile(String filePath) async {
  if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) {
    return null;
  }
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final input = InputImage.fromFilePath(filePath);
    final recognized = await recognizer.processImage(input);
    return parsePhilippineIdText(recognized.text);
  } catch (_) {
    return null;
  } finally {
    await recognizer.close();
  }
}

/// Pure-Dart parser for common Philippine Government IDs with generic fallback.
IdOcrResult parsePhilippineIdText(String rawText) {
  final lines = rawText
      .split(RegExp(r'\r?\n'))
      .map((l) => l.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();

  if (lines.isEmpty) {
    return IdOcrResult(rawText: rawText.trim());
  }

  final upperAll = lines.join('\n').toUpperCase();
  final detectedIdType = _detectIdType(upperAll);
  final fullName = _extractFullName(lines, upperAll);
  final address = _extractAddress(lines);

  return IdOcrResult(
    detectedIdType: detectedIdType,
    fullName: fullName,
    address: address,
    rawText: rawText.trim(),
  );
}

String? _detectIdType(String upperAll) {
  if (upperAll.contains('PHILIPPINE IDENTIFICATION') ||
      upperAll.contains('PAMBANSANG PAGKAKAKILANLAN') ||
      upperAll.contains('PHILSYS') ||
      upperAll.contains('PSN')) {
    return 'Philippine National ID (PhilSys)';
  }
  if (upperAll.contains('DRIVER') && upperAll.contains('LICENSE') ||
      upperAll.contains('LAND TRANSPORTATION OFFICE')) {
    return "LTO Driver's License";
  }
  if (upperAll.contains('UNIFIED MULTI-PURPOSE') ||
      upperAll.contains('UNIFIED MULTIPURPOSE') ||
      upperAll.contains('UMID') ||
      upperAll.contains('CRN')) {
    return 'UMID';
  }
  if (upperAll.contains('PASSPORT') ||
      upperAll.contains('PASAPORTE') ||
      RegExp(r'P<PHL').hasMatch(upperAll)) {
    return 'Philippine Passport';
  }
  if (upperAll.contains('POSTAL') || upperAll.contains('PHLPOST')) {
    return 'Postal ID';
  }
  if (upperAll.contains('PHILHEALTH') ||
      upperAll.contains('PHILIPPINE HEALTH INSURANCE')) {
    return 'PhilHealth ID';
  }
  if (upperAll.contains('PROFESSIONAL REGULATION COMMISSION') ||
      upperAll.contains('PRC')) {
    return 'PRC ID';
  }
  if (upperAll.contains('COMELEC') ||
      upperAll.contains('VOTER') ||
      upperAll.contains('COMMISSION ON ELECTIONS')) {
    return "Voter's ID";
  }
  if (upperAll.contains('SOCIAL SECURITY SYSTEM') ||
      RegExp(r'\bSSS\b').hasMatch(upperAll)) {
    return 'SSS ID';
  }
  if (upperAll.contains('BUREAU OF INTERNAL REVENUE') ||
      RegExp(r'\bTIN\b').hasMatch(upperAll)) {
    return 'TIN ID';
  }
  return null;
}

const _fieldStopLabels = <String>[
  'DATE OF BIRTH',
  'BIRTHDATE',
  'BIRTH DATE',
  'BIRTH PLACE',
  'PLACE OF BIRTH',
  'SEX',
  'GENDER',
  'NATIONALITY',
  'CITIZENSHIP',
  'HEIGHT',
  'WEIGHT',
  'LICENSE',
  'EXPIR',
  'VALID UNTIL',
  'VALIDITY',
  'BLOOD',
  'ISSUED',
  'DATE ISSUED',
  'SIGNATURE',
  'ID NO',
  'CRN',
  'PSN',
  'TIN',
  'AGENCY',
  'EYES',
  'RESTRICT',
  'CONDITION',
  'CIVIL STATUS',
  'MARITAL STATUS',
  'OCCUPATION',
];

const _headerNoiseWords = <String>[
  'REPUBLIC',
  'PHILIPPINES',
  'REPUBLIKA',
  'PILIPINAS',
  'IDENTIFICATION',
  'PAMBANSANG',
  'PAGKAKAKILANLAN',
  'PHILIPPINE',
  'DEPARTMENT',
  'TRANSPORTATION',
  'OFFICE',
  'COMMISSION',
  'AUTHORITY',
  'STATISTICS',
  'LICENSE',
  'DRIVER',
  'UNIFIED',
  'PURPOSE',
  'CARD',
  'POSTAL',
  'PASSPORT',
  'PASAPORTE',
  'PHILHEALTH',
  'CORPORATION',
  'INSURANCE',
  'SOCIAL',
  'SECURITY',
  'SYSTEM',
  'INTERNAL',
  'REVENUE',
  'BUREAU',
  'GOVERNMENT',
  'SIGNATURE',
  'HOLDER',
  'SPECIMEN',
  'SAMPLE',
  'SURNAME',
  'LAST NAME',
  'APELYIDO',
  'GIVEN NAME',
  'FIRST NAME',
  'MIDDLE NAME',
  'PANGALAN',
  'ADDRESS',
  'TIRAHAN',
  'BIRTH',
  'NATIONALITY',
  'CITIZENSHIP',
  'MALE',
  'FEMALE',
];

bool _isKnownLabelLine(String upperLine) {
  for (final stop in _fieldStopLabels) {
    if (upperLine == stop ||
        upperLine.startsWith('$stop:') ||
        upperLine.startsWith('$stop ') ||
        upperLine.contains('/$stop')) {
      return true;
    }
  }
  if (RegExp(
    r'^(LAST NAME|SURNAME|APELYIDO|GIVEN NAMES?|FIRST NAME|MGA PANGALAN|MIDDLE NAME|GITNANG (APELYIDO|PANGALAN)|FULL ?NAME|NAME|PANGALAN|ADDRESS|TIRAHAN|RESIDENCE|HOME ADDRESS|PRESENT ADDRESS|PERMANENT ADDRESS)\b',
  ).hasMatch(upperLine)) {
    return true;
  }
  return false;
}

String? _extractLabeledValue(
  List<String> lines,
  List<RegExp> labelPatterns, {
  bool rejectDigits = false,
}) {
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    for (final pattern in labelPatterns) {
      final match = pattern.firstMatch(line);
      if (match == null) continue;

      final after = line.substring(match.end).replaceFirst(RegExp(r'^[:\-\s/]+'), '').trim();
      if (after.isNotEmpty &&
          !_isKnownLabelLine(after.toUpperCase()) &&
          (!rejectDigits || !RegExp(r'\d').hasMatch(after))) {
        return after;
      }

      if (i + 1 < lines.length) {
        final next = lines[i + 1].trim();
        if (next.isNotEmpty &&
            !_isKnownLabelLine(next.toUpperCase()) &&
            (!rejectDigits || !RegExp(r'\d').hasMatch(next))) {
          return next;
        }
      }
    }
  }
  return null;
}

String? _extractPassportMrzName(String upperAll) {
  final mrzMatch = RegExp(r'P<[A-Z<]{3}([A-Z<]+)<<([A-Z<]+)').firstMatch(upperAll);
  if (mrzMatch == null) return null;
  final surname = mrzMatch.group(1)?.replaceAll('<', ' ').replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
  final given = mrzMatch.group(2)?.replaceAll('<', ' ').replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
  final combined = '$given $surname'.trim();
  if (combined.split(' ').length < 2) return null;
  return _normalizeNameDisplay(combined);
}

String? _extractFullName(List<String> lines, String upperAll) {
  // 1. Passport MRZ
  final mrzName = _extractPassportMrzName(upperAll);
  if (mrzName != null) return mrzName;

  // 2. Separate labeled fields (PhilSys, UMID, Passport, etc.)
  final lastName = _extractLabeledValue(
    lines,
    [
      RegExp(
        r'^(?:LAST\s*NAME|SURNAME|FAMILY\s*NAME|APELYIDO)(?:\s*/\s*(?:LAST\s*NAME|SURNAME|APELYIDO))*',
        caseSensitive: false,
      ),
    ],
    rejectDigits: true,
  );
  final givenName = _extractLabeledValue(
    lines,
    [
      RegExp(
        r'^(?:GIVEN\s*NAMES?|FIRST\s*NAME|MGA\s*PANGALAN)(?:\s*/\s*(?:GIVEN\s*NAMES?|FIRST\s*NAME|MGA\s*PANGALAN))*',
        caseSensitive: false,
      ),
    ],
    rejectDigits: true,
  );
  final middleName = _extractLabeledValue(
    lines,
    [
      RegExp(
        r'^(?:MIDDLE\s*NAME|GITNANG\s*(?:APELYIDO|PANGALAN))(?:\s*/\s*(?:MIDDLE\s*NAME|GITNANG\s*(?:APELYIDO|PANGALAN)))*',
        caseSensitive: false,
      ),
    ],
    rejectDigits: true,
  );

  if (lastName != null && givenName != null) {
    final parts = [givenName, ?middleName, lastName];
    return _normalizeNameDisplay(parts.join(' '));
  }

  // 3. Combined labeled field (LTO Driver's License or generic "Name:")
  final combinedLabeled = _extractLabeledValue(
    lines,
    [
      RegExp(
        r'^(?:LAST\s*NAME\s*,\s*FIRST\s*NAME(?:\s*,?\s*MIDDLE\s*NAME)?|FULL\s*NAME|NAME|PANGALAN)',
        caseSensitive: false,
      ),
    ],
    rejectDigits: true,
  );
  if (combinedLabeled != null) {
    final normalized = _parsePossibleLastFirstFormat(combinedLabeled);
    if (normalized != null) return normalized;
  }

  // 4. Generic fallback: look for a clean alphabetic name line (or "LAST, FIRST MIDDLE")
  for (final line in lines) {
    final upper = line.toUpperCase();
    if (_isKnownLabelLine(upper)) continue;
    if (RegExp(r'\d').hasMatch(line)) continue;
    if (_looksLikeNoiseHeader(upper)) continue;

    if (line.contains(',')) {
      final parsed = _parsePossibleLastFirstFormat(line);
      if (parsed != null) return parsed;
    }

    final words = line
        .replaceAll(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ.\-\s]'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length >= 2 && words.length <= 5) {
      final alphaWords = words.where((w) => RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]{2,}').hasMatch(w));
      if (alphaWords.length >= 2) {
        return _normalizeNameDisplay(words.join(' '));
      }
    }
  }

  return null;
}

bool _looksLikeNoiseHeader(String upperLine) {
  var hits = 0;
  for (final word in _headerNoiseWords) {
    if (upperLine.contains(word)) {
      hits++;
      if (hits >= 1 && (word.length >= 6 || upperLine == word)) {
        return true;
      }
    }
  }
  return false;
}

String? _parsePossibleLastFirstFormat(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ,.\-\s]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (cleaned.isEmpty) return null;
  if (cleaned.contains(',')) {
    final segments = cleaned.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (segments.length >= 2) {
      final last = segments.first;
      final rest = segments.sublist(1).join(' ');
      final combined = '$rest $last'.trim();
      if (combined.split(RegExp(r'\s+')).length >= 2) {
        return _normalizeNameDisplay(combined);
      }
    }
  }
  final words = cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.length >= 2 && words.length <= 6) {
    return _normalizeNameDisplay(words.join(' '));
  }
  return null;
}

String? _extractAddress(List<String> lines) {
  final addressLabel = RegExp(
    r'^(?:PRESENT\s+|PERMANENT\s+|HOME\s+)?(?:ADDRESS|TIRAHAN|RESIDENCE)(?:\s*/\s*(?:ADDRESS|TIRAHAN))*\b',
    caseSensitive: false,
  );

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final match = addressLabel.firstMatch(line);
    if (match == null) continue;

    final collected = <String>[];
    final after = line.substring(match.end).replaceFirst(RegExp(r'^[:\-\s/]+'), '').trim();
    if (after.isNotEmpty && !_isKnownLabelLine(after.toUpperCase())) {
      collected.add(after);
    }

    for (var j = i + 1; j < lines.length && collected.length < 3; j++) {
      final next = lines[j].trim();
      final upperNext = next.toUpperCase();
      if (next.isEmpty || _isKnownLabelLine(upperNext) || _looksLikeNoiseHeader(upperNext)) {
        break;
      }
      collected.add(next);
    }

    if (collected.isNotEmpty) {
      return _normalizeAddressDisplay(collected.join(', '));
    }
  }

  // Generic fallback: look for lines containing common Philippine address markers
  final phAddressMarker = RegExp(
    r'\b(?:BRGY\.?|BARANGAY|PUROK|SITIO|ST\.?|STREET|AVE\.?|AVENUE|BLVD|SUBD\.?|SUBDIVISION|BLK|LOT|PHASE|CITY|MUNICIPALITY|PROVINCE|METRO MANILA|QUEZON|MAKATI|CEBU|DAVAO|ILOILO)\b',
    caseSensitive: false,
  );
  final fallbackLines = <String>[];
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final upper = line.toUpperCase();
    if (_looksLikeNoiseHeader(upper) || _isKnownLabelLine(upper)) continue;
    if (phAddressMarker.hasMatch(line)) {
      fallbackLines.add(line);
      if (i + 1 < lines.length) {
        final next = lines[i + 1];
        final upperNext = next.toUpperCase();
        if (!_isKnownLabelLine(upperNext) &&
            !_looksLikeNoiseHeader(upperNext) &&
            (phAddressMarker.hasMatch(next) || RegExp(r'\b\d{4}\b').hasMatch(next))) {
          fallbackLines.add(next);
        }
      }
      break;
    }
  }

  if (fallbackLines.isNotEmpty) {
    return _normalizeAddressDisplay(fallbackLines.join(', '));
  }
  return null;
}

String _normalizeNameDisplay(String raw) {
  const preserveUpper = {'II', 'III', 'IV', 'VI'};
  const suffixTitle = {'JR': 'Jr.', 'JR.': 'Jr.', 'SR': 'Sr.', 'SR.': 'Sr.'};

  final tokens = raw.trim().split(RegExp(r'\s+'));
  final out = <String>[];
  for (final tok in tokens) {
    final clean = tok.replaceAll(',', '').trim();
    if (clean.isEmpty) continue;
    final upper = clean.toUpperCase();
    if (preserveUpper.contains(upper)) {
      out.add(upper);
    } else if (suffixTitle.containsKey(upper)) {
      out.add(suffixTitle[upper]!);
    } else if (clean.length == 1) {
      out.add('$upper.');
    } else {
      out.add(_titleCaseWord(clean));
    }
  }
  return out.join(' ');
}

String _normalizeAddressDisplay(String raw) {
  final collapsed = raw
      .replaceAll(RegExp(r'\s*,\s*'), ', ')
      .replaceAll(RegExp(r'(,\s*){2,}'), ', ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[,.\s]+|[,.\s]+$'), '')
      .trim();
  if (collapsed.isEmpty) return '';

  // Only normalize casing if the extracted address is mostly ALL CAPS.
  final letters = collapsed.replaceAll(RegExp(r'[^A-Za-z]'), '');
  final upperCount = collapsed.replaceAll(RegExp(r'[^A-Z]'), '').length;
  final mostlyUpper = letters.isNotEmpty && (upperCount / letters.length) > 0.75;
  if (!mostlyUpper) return collapsed;

  const keepLower = {'of', 'the', 'and', 'del', 'de', 'la', 'las', 'los'};
  return collapsed
      .split(' ')
      .asMap()
      .entries
      .map((entry) {
        final w = entry.value;
        final lower = w.toLowerCase();
        if (entry.key > 0 && keepLower.contains(lower)) return lower;
        if (RegExp(r'^BRGY\.?,?$', caseSensitive: false).hasMatch(w)) {
          return w.endsWith(',') ? 'Brgy.,' : 'Brgy.';
        }
        return _titleCaseWord(w);
      })
      .join(' ');
}

String _titleCaseWord(String word) {
  if (word.isEmpty) return word;
  // Preserve alphanumeric codes like "3A", "12B" or hyphenated names.
  if (word.contains('-')) {
    return word.split('-').map(_titleCaseWord).join('-');
  }
  final lower = word.toLowerCase();
  final match = RegExp(r'^([^a-zà-öø-ÿ]*)([a-zà-öø-ÿ])(.*)$').firstMatch(lower);
  if (match == null) return word;
  return '${match.group(1)}${match.group(2)!.toUpperCase()}${match.group(3)}';
}
