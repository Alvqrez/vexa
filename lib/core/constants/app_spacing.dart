/// 4-pt spacing scale and layout constants.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 48;

  static const double screenPadding = 20;

  /// Default container radius. Tightened from 20 → 16: large uniform radii
  /// on every surface read as "template"; hierarchy now comes from surface
  /// tone and hairlines. See [AppRadii] for the full scale.
  static const double cardRadius = 16;
  static const double cardRadiusL = 22;
  static const double pillRadius = 100;

  /// Height of the floating glass tab capsule (and of the quick-add circle).
  static const double bottomNavHeight = 68;

  /// Gap between the capsule and the system inset (gesture bar / buttons).
  static const double bottomNavBottomPadding = 12;

  /// Side margin of the capsule and gap between capsule and quick-add circle.
  static const double bottomNavSide = 16;
  static const double bottomNavGap = 10;

  /// Minimum touch target (Material / HIG).
  static const double minTouchTarget = 44;
}

/// Radius scale. Prefer these over literal `BorderRadius.circular(n)`.
abstract final class AppRadii {
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 16;
  static const double xl = 22;
  static const double pill = 100;
}
