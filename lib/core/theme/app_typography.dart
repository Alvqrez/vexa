import 'package:flutter/material.dart';

/// Vexa type scale.
///
/// * Families: Manrope for everything (text, labels, amounts, titles —
///   tracked tighter at display sizes) and Geist Mono (tickers, quantities).
///   Both are bundled in `assets/fonts` (SIL OFL) — no runtime font download,
///   so the release build renders the intended typography offline.
/// * Hierarchy comes from weight and colour before size. Display sizes are
///   reserved for the single most important figure on a screen.
/// * Every style that can render money uses tabular figures so columns of
///   amounts align and values don't jitter while animating.
///
/// No colour is set — styles inherit from the theme. Apply `.copyWith(color:)`
/// at the call site when needed.
abstract final class AppTypography {
  static const String family = 'Manrope';
  static const String displayFamily = 'Manrope';
  static const String monoFamily = 'GeistMono';

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  static const TextStyle _base = TextStyle(
    fontFamily: family,
    letterSpacing: -0.1,
    fontFeatures: _tabular,
  );

  /// Manrope at −0.03em, the approved tracking for figures and titles.
  static TextStyle _display(
    double size, {
    FontWeight weight = FontWeight.w600,
    double height = 1.05,
  }) => TextStyle(
    fontFamily: displayFamily,
    fontFeatures: _tabular,
    fontSize: size,
    fontWeight: weight,
    letterSpacing: -0.03 * size,
    height: height,
  );

  // ── Display (hero figures) ───────────────────────────────────────────────
  /// The one hero amount of a screen (net worth, portfolio value).
  static TextStyle get hero => _display(46, height: 1.0);

  static TextStyle get displayXL => _display(44, height: 1.0);

  static TextStyle get displayL => _display(36, height: 1.05);

  static TextStyle get displayM => _display(30, height: 1.1);

  /// Large tab title ("Cuentas", "Invertir").
  static TextStyle get titleL => _display(34, height: 1.1);

  // ── Headings ─────────────────────────────────────────────────────────────
  static TextStyle get headingL => _display(24, height: 1.2);

  static TextStyle get headingM => _display(19, height: 1.25);

  static TextStyle get headingS => _display(16, height: 1.3);

  // ── Body ─────────────────────────────────────────────────────────────────
  static TextStyle get bodyL => _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.15,
    height: 1.5,
  );

  static TextStyle get bodyM => _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    height: 1.45,
  );

  static TextStyle get bodyS => _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.05,
    height: 1.4,
  );

  // ── Labels ───────────────────────────────────────────────────────────────
  static TextStyle get labelL => _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.05,
    height: 1.3,
  );

  static TextStyle get labelM => _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    height: 1.3,
  );

  static TextStyle get labelS => _base.copyWith(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    height: 1.3,
  );

  /// Section eyebrow (uppercase, tracked). Use sparingly — one per section.
  static TextStyle get eyebrow => _base.copyWith(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 1.0,
    height: 1.2,
  );

  // ── Mono (tickers, quantities, precise data) ─────────────────────────────
  static TextStyle get monoL => const TextStyle(
    fontFamily: monoFamily,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.3,
  );

  static TextStyle get monoS => const TextStyle(
    fontFamily: monoFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  // ── Amounts ──────────────────────────────────────────────────────────────
  /// Primary money figure in a row or tile.
  static TextStyle get amountM => _display(
    15,
    weight: FontWeight.w600,
    height: 1.2,
  ).copyWith(letterSpacing: -0.3);

  /// Secondary figure (row subtitle, delta).
  static TextStyle get amountS => _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.1,
    height: 1.2,
  );
}
