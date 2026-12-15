import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

/// Light and dark themes. The app follows the phone's setting (NFR-6).
abstract final class AppTheme {
  /// Colors of the light theme, built from [AppColors].
  static const ColorScheme lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.lightPrimary,
    onPrimary: AppColors.lightOnPrimary,
    primaryContainer: AppColors.lightPrimaryContainer,
    onPrimaryContainer: AppColors.lightOnPrimaryContainer,
    secondary: AppColors.lightPrimary,
    onSecondary: AppColors.lightOnPrimary,
    secondaryContainer: AppColors.lightPrimaryContainer,
    onSecondaryContainer: AppColors.lightOnPrimaryContainer,
    tertiaryContainer: AppColors.lightWarningContainer,
    onTertiaryContainer: AppColors.lightOnWarningContainer,
    error: AppColors.lightError,
    onError: AppColors.lightOnError,
    surface: AppColors.lightBackground,
    onSurface: AppColors.lightOnSurface,
    onSurfaceVariant: AppColors.lightOnSurfaceVariant,
    surfaceContainerLowest: AppColors.lightCard,
    surfaceContainerLow: AppColors.lightCard,
    surfaceContainer: AppColors.lightCard,
    outline: AppColors.lightOutline,
  );

  /// Colors of the dark theme, built from [AppColors].
  static const ColorScheme darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.darkPrimary,
    onPrimary: AppColors.darkOnPrimary,
    primaryContainer: AppColors.darkPrimaryContainer,
    onPrimaryContainer: AppColors.darkOnPrimaryContainer,
    secondary: AppColors.darkPrimary,
    onSecondary: AppColors.darkOnPrimary,
    secondaryContainer: AppColors.darkPrimaryContainer,
    onSecondaryContainer: AppColors.darkOnPrimaryContainer,
    tertiaryContainer: AppColors.darkWarningContainer,
    onTertiaryContainer: AppColors.darkOnWarningContainer,
    error: AppColors.darkError,
    onError: AppColors.darkOnError,
    surface: AppColors.darkBackground,
    onSurface: AppColors.darkOnSurface,
    onSurfaceVariant: AppColors.darkOnSurfaceVariant,
    surfaceContainerLowest: AppColors.darkCard,
    surfaceContainerLow: AppColors.darkCard,
    surfaceContainer: AppColors.darkCard,
    outline: AppColors.darkOutline,
  );

  /// The full light theme: [lightScheme] plus button, card, field, and tab bar styles.
  static ThemeData get light => _build(lightScheme);
  /// The full dark theme: [darkScheme] plus button, card, field, and tab bar styles.
  static ThemeData get dark => _build(darkScheme);

  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true);
    final radius = BorderRadius.circular(12);
    const minSize = Size(AppConstants.minTouchTarget, AppConstants.minTouchTarget);

    return base.copyWith(
      scaffoldBackgroundColor: scheme.surface,
      textTheme: AppTextStyles.apply(base.textTheme),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainer,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.35)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: radius),
          side: BorderSide(color: scheme.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: minSize),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outline)),
        enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outline)),
        focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.primary, width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.error)),
        focusedErrorBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.error, width: 2)),
        helperMaxLines: 2,
        errorMaxLines: 2,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
      ),
      listTileTheme: ListTileThemeData(minVerticalPadding: 12, iconColor: scheme.onSurfaceVariant),
    );
  }
}
