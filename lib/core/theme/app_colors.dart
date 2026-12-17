import 'package:flutter/material.dart';

import 'app_accent.dart';

/// Vexa colour tokens — "liquid glass" identity (Dec 2026 redesign).
///
/// Design intent (see docs/architecture/DESIGN_SYSTEM.md):
/// * Deep blue-black base lit by a single-hue "aurora" of the accent
///   (`VxBackdrop`), with translucent glass surfaces on top (`VxGlass`).
/// * One accent (Ion blue). It marks interaction, selection and focus; it
///   never encodes financial meaning.
/// * Semantic colours (positive / negative / warning) are reserved for
///   financial data and always travel with a sign (+ / −).
///
/// Token NAMES are stable: they are referenced from ~800 call sites. Change
/// values here, never rename without a migration. The historical `emerald*`
/// names now hold the accent (Ion); prefer the `accent*` aliases in new code.
abstract final class AppColors {
  // ── Backgrounds (dark, primary experience) ───────────────────────────────
  static const Color background = Color(0xFF07080C);
  static const Color surface = Color(0xFF0D0F15);
  static const Color card = Color(0xFF12141B);
  static const Color cardElevated = Color(0xFF191C25);

  /// Backdrop gradient stops (top → bottom) under the aurora. The top is
  /// tinted by the live accent (Ion blue gives the original #0A0E19).
  static Color get backdropTop =>
      Color.lerp(const Color(0xFF07080C), accent, 0.05)!;
  static const Color backdropMid = Color(0xFF07080C);

  /// Native splash background (pubspec `flutter_native_splash`). The app's
  /// splash starts on it so the hand-off shows no seam.
  static const Color splashBase = Color(0xFF09090F);
  static const Color backdropBottom = Color(0xFF060608);

  // ── Glass & hairlines ────────────────────────────────────────────────────
  static const Color glassLight = Color(0x0FFFFFFF);
  static const Color glassMedium = Color(0x17FFFFFF);
  static const Color glassBorder = Color(0x1FFFFFFF);
  static const Color glassBorderStrong = Color(0x29FFFFFF);

  // ── Accent (Ion) ─────────────────────────────────────────────────────────
  // Live values: they follow Ajustes › Apariencia › Color (`AppAccent`).
  // Not `const` on purpose, so the whole app can switch accent at runtime.
  static Color get emerald => AppAccent.current;
  static Color get emeraldDim => darkerShade(AppAccent.current);
  static Color get emeraldGlow => AppAccent.current.withAlpha(0x33);
  static Color get emeraldSurface => AppAccent.current.withAlpha(0x24);

  static Color get accent => emerald;
  static Color get accentDim => emeraldDim;
  static Color get accentGlow => emeraldGlow;
  static Color get accentSurface => emeraldSurface;

  // Secondary data colour (charts, neutral informational states). Cyan, so it
  // reads apart from the Ion accent.
  static const Color petroleum = Color(0xFF4FC6D4);
  static const Color petroleumLight = Color(0xFF7AD8E2);
  static const Color petroleumSurface = Color(0x1F4FC6D4);

  // ── Typography (dark) ────────────────────────────────────────────────────
  // Raised greys: legible on glass over the aurora.
  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFFC2C6D2);
  static const Color textTertiary = Color(0xFFA6ABBA);
  static const Color textMuted = Color(0xFF7C8191);
  static const Color textInverse = Color(0xFF07080C);

  /// Dimmed cents next to a large amount.
  static const Color cents = Color(0xFF8E93A3);

  // ── Semantic ─────────────────────────────────────────────────────────────
  static const Color positive = Color(0xFF3DD68C);
  static const Color positiveSurface = Color(0x243DD68C);
  static const Color negative = Color(0xFFFF6363);
  static const Color negativeSurface = Color(0x24FF6363);
  static const Color warning = Color(0xFFF5B841);
  static const Color warningSurface = Color(0x24F5B841);

  // ── Gradient stops ───────────────────────────────────────────────────────
  static Color get gradientTop => backdropTop;
  static const Color gradientBottom = backdropBottom;

  // ── Light mode ───────────────────────────────────────────────────────────
  static const Color lightBackground = Color(0xFFF5F5F3);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCardElevated = Color(0xFFEDEDEA);

  static const Color lightGlass = Color(0x08000000);
  static const Color lightGlassBorder = Color(0x14000000);

  static const Color lightTextPrimary = Color(0xFF111214);
  static const Color lightTextSecondary = Color(0xFF55565E);
  static const Color lightTextTertiary = Color(0xFF7C7D86);

  // ── Category colours ─────────────────────────────────────────────────────
  // Slightly desaturated so a category grid never out-shouts the figures.
  static const Color catFood = Color(0xFFE59A7B);
  static const Color catFoodSurface = Color(0x24E59A7B);
  static const Color catTransport = Color(0xFF7FADD6);
  static const Color catTransportSurface = Color(0x247FADD6);
  static const Color catShopping = Color(0xFFB99CC8);
  static const Color catShoppingSurface = Color(0x24B99CC8);
  static const Color catEntertainment = Color(0xFFDDBE6A);
  static const Color catEntertainmentSurface = Color(0x24DDBE6A);
  static const Color catHealth = Color(0xFF86BDB6);
  static const Color catHealthSurface = Color(0x2486BDB6);
  static const Color catOther = Color(0xFFA7B1B7);
  static const Color catOtherSurface = Color(0x24A7B1B7);

  // ── Data-visualisation palette ───────────────────────────────────────────
  // Ordered for categorical series (allocation, breakdowns). Validated for
  // distinguishability on the dark surface; never encode meaning by colour
  // alone — charts also carry labels/legends.
  static const List<Color> series = [
    Color(0xFF3F8CFF), // ion
    Color(0xFF4FC6D4), // cyan
    Color(0xFFF5B841), // amber
    Color(0xFF3DD68C), // mint
    Color(0xFFE59A7B), // clay
    Color(0xFFE88AA0), // rose
    Color(0xFFA7B1B7), // slate
  ];
}
