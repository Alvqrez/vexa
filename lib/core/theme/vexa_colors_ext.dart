import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Theme-aware color resolver. Use [BuildContext.colors] to obtain one.
///
/// Selects the correct light / dark variant for every theme-sensitive token.
/// Brand / semantic colors (accent, negative, category swatches…) are the
/// same in both modes and are available directly from [AppColors].
class VexaColors {
  const VexaColors._(this._dark);
  final bool _dark;

  static VexaColors of(BuildContext context) =>
      VexaColors._(Theme.of(context).brightness == Brightness.dark);

  // ── Backgrounds ─────────────────────────────────────────────────────────
  Color get background =>
      _dark ? AppColors.background : AppColors.lightBackground;
  Color get surface => _dark ? AppColors.surface : AppColors.lightSurface;
  Color get card => _dark ? AppColors.card : AppColors.lightCard;
  Color get cardElevated =>
      _dark ? AppColors.cardElevated : AppColors.lightCardElevated;

  // ── Glass / overlays ────────────────────────────────────────────────────
  Color get glass => _dark ? AppColors.glassLight : AppColors.lightGlass;
  Color get glassMedium => _dark ? AppColors.glassMedium : AppColors.lightGlass;
  Color get glassBorder =>
      _dark ? AppColors.glassBorder : AppColors.lightGlassBorder;
  Color get glassBorderStrong =>
      _dark ? AppColors.glassBorderStrong : AppColors.lightGlassBorder;

  /// Neutral "ink" at [alpha]: white on dark, near-black on light. Use for
  /// subtle surface tints, hairlines, pressed/selected fills and input fills
  /// that must stay visible in BOTH themes (replaces hard-coded
  /// `Colors.white.withValues(alpha: …)`, which vanishes on light surfaces).
  Color ink(double alpha) => (_dark ? Colors.white : AppColors.lightTextPrimary)
      .withValues(alpha: alpha);

  // ── Typography ──────────────────────────────────────────────────────────
  Color get textPrimary =>
      _dark ? AppColors.textPrimary : AppColors.lightTextPrimary;
  Color get textSecondary =>
      _dark ? AppColors.textSecondary : AppColors.lightTextSecondary;
  Color get textTertiary =>
      _dark ? AppColors.textTertiary : AppColors.lightTextTertiary;
  Color get textMuted =>
      _dark ? AppColors.textMuted : AppColors.lightTextTertiary;
  Color get cents => _dark ? AppColors.cents : AppColors.lightTextTertiary;

  // ── Gradient stops ──────────────────────────────────────────────────────
  Color get gradientTop =>
      _dark ? AppColors.gradientTop : AppColors.lightBackground;
  Color get gradientBottom =>
      _dark ? AppColors.gradientBottom : AppColors.lightBackground;
}

extension VexaColorsX on BuildContext {
  VexaColors get colors => VexaColors.of(this);
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
