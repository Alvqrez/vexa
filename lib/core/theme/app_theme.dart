import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_typography.dart';
import '../constants/app_spacing.dart';
import '../router/app_transitions.dart';

const _transitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: VexaPageTransitionsBuilder(),
    TargetPlatform.iOS: VexaPageTransitionsBuilder(),
    TargetPlatform.macOS: VexaPageTransitionsBuilder(),
    TargetPlatform.windows: VexaPageTransitionsBuilder(),
    TargetPlatform.linux: VexaPageTransitionsBuilder(),
  },
);

/// Material theme for Vexa. Dark is the primary experience; light is kept
/// because it is an existing user-facing setting.
///
/// Component themes are defined here so stock Material widgets (inputs,
/// sheets, snackbars, dialogs, buttons) match the design system without
/// per-screen styling.
abstract final class AppTheme {
  static ThemeData get light => _build(
    brightness: Brightness.light,
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    card: AppColors.lightCard,
    cardElevated: AppColors.lightCardElevated,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textTertiary: AppColors.lightTextTertiary,
    hairline: AppColors.lightGlassBorder,
    fill: AppColors.lightGlass,
  );

  static ThemeData get dark => _build(
    brightness: Brightness.dark,
    background: AppColors.background,
    surface: AppColors.surface,
    card: AppColors.card,
    cardElevated: AppColors.cardElevated,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    hairline: AppColors.glassBorder,
    fill: AppColors.glassLight,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surface,
    required Color card,
    required Color cardElevated,
    required Color textPrimary,
    required Color textSecondary,
    required Color textTertiary,
    required Color hairline,
    required Color fill,
  }) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.emerald,
      onPrimary: Colors.white,
      secondary: AppColors.petroleum,
      onSecondary: isDark ? AppColors.textPrimary : Colors.white,
      error: AppColors.negative,
      onError: Colors.white,
      surface: surface,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      surfaceContainerLowest: background,
      surfaceContainerLow: surface,
      surfaceContainer: card,
      surfaceContainerHigh: cardElevated,
      surfaceContainerHighest: cardElevated,
      outline: hairline,
      outlineVariant: hairline,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: AppTypography.family,
      colorScheme: scheme,
    );

    final radius = BorderRadius.circular(AppRadii.md);
    final sheet = isDark ? const Color(0xFF141821) : Colors.white;
    final rim = isDark ? const Color(0x24FFFFFF) : const Color(0x14000000);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      canvasColor: background,
      dividerColor: hairline,
      textTheme: base.textTheme.apply(
        fontFamily: AppTypography.family,
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.headingS.copyWith(color: textPrimary),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        ),
      ),
      dividerTheme: DividerThemeData(color: hairline, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fill,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        hintStyle: AppTypography.bodyM.copyWith(color: textTertiary),
        labelStyle: AppTypography.bodyM.copyWith(color: textSecondary),
        floatingLabelStyle: AppTypography.labelM.copyWith(color: textSecondary),
        helperStyle: AppTypography.labelS.copyWith(color: textTertiary),
        errorStyle: AppTypography.labelS.copyWith(color: AppColors.negative),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: AppColors.emerald, width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.negative),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: AppColors.negative, width: 1.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // Revolut-style primary: white on dark, ink on light.
          backgroundColor: isDark ? Colors.white : AppColors.lightTextPrimary,
          foregroundColor: isDark ? Colors.black : Colors.white,
          disabledBackgroundColor: fill,
          disabledForegroundColor: textTertiary,
          minimumSize: const Size(64, 50),
          textStyle: AppTypography.labelL.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: const StadiumBorder(),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          minimumSize: const Size(64, 50),
          side: BorderSide(color: hairline),
          textStyle: AppTypography.labelL.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.emerald,
          minimumSize: const Size(44, 44),
          textStyle: AppTypography.labelL,
        ),
      ),
      // Sheets and dialogs: a lifted glass tone with a bright rim. Sheets that
      // need real blur wrap their content in VxSheetSurface.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: sheet,
        modalBackgroundColor: sheet,
        surfaceTintColor: Colors.transparent,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          side: BorderSide(color: rim),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: sheet,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: rim),
        ),
        titleTextStyle: AppTypography.headingS.copyWith(color: textPrimary),
        contentTextStyle: AppTypography.bodyM.copyWith(color: textSecondary),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: sheet,
        contentTextStyle: AppTypography.labelL.copyWith(color: textPrimary),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: hairline),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          visualDensity: VisualDensity.compact,
          textStyle: WidgetStatePropertyAll(AppTypography.labelL),
          side: WidgetStatePropertyAll(BorderSide(color: hairline)),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.emerald,
        linearTrackColor: fill,
        circularTrackColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.emerald : null,
        ),
      ),
      splashFactory: InkRipple.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: fill,
      pageTransitionsTheme: _transitions,
    );
  }
}
