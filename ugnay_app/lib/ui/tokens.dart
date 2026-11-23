import 'package:flutter/material.dart';

/// Palette derived from the landing screen's balance card.
class FinColors {
  FinColors._();

  static const ink = Color(0xFF111827);
  static const muted = Color(0xFF6B7280);
  static const faint = Color(0xFF9CA3AF);
  static const border = Color(0xFFEEF0F3);
  static const page = Color(0xFFF4F8FF);

  static const blue = Color(0xFF2563EB);
  static const blueSoft = Color(0xFFEAF3FF);
  static const navy = Color(0xFF123B75);
  static const gradient = <Color>[navy, blue];

  static const success = Color(0xFF16A34A);
  static const successSoft = Color(0xFFECFDF3);
  static const danger = Color(0xFFEF4444);
  static const dangerSoft = Color(0xFFFEF2F2);
  static const neutral = Color(0xFF6B7280);
  static const neutralSoft = Color(0xFFF3F4F6);
  static const skeleton = Color(0xFFF8FAFC);
}

class FinSpace {
  FinSpace._();

  static const x4 = 4.0;
  static const x8 = 8.0;
  static const x12 = 12.0;
  static const x16 = 16.0;
  static const x20 = 20.0;
  static const x24 = 24.0;
  static const x32 = 32.0;
}

class FinRadius {
  FinRadius._();

  static const row = 12.0;
  static const group = 20.0;
  static const pill = 999.0;
}

class FinText {
  FinText._();

  static const display = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: FinColors.ink,
    letterSpacing: -0.4,
    height: 1.2,
  );

  static const title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: FinColors.ink,
    letterSpacing: -0.2,
    height: 1.2,
  );

  static const rowTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: FinColors.ink,
    height: 1.3,
  );

  static const body = TextStyle(
    fontSize: 14,
    color: FinColors.ink,
    height: 1.4,
  );

  static const meta = TextStyle(
    fontSize: 12,
    color: FinColors.muted,
    height: 1.35,
  );

  static const label = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: FinColors.muted,
    letterSpacing: 0.6,
  );

  static const money = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: FinColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const moneyBig = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: FinColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static const numeral = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: FinColors.ink,
    fontFeatures: [FontFeature.tabularFigures()],
    height: 1,
  );
}
