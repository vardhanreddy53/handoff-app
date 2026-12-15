import 'package:flutter/material.dart';

/// Text styles. Sizes come from Material 3 so they scale with the system text size (NFR-6);
/// only weights are changed to match the wireframes.
abstract final class AppTextStyles {
  /// Returns [base] with heavier titles, headlines, and button labels. Sizes stay the same.
  static TextTheme apply(TextTheme base) {
    return base.copyWith(
      displaySmall: base.displaySmall?.copyWith(fontWeight: FontWeight.w700),
      headlineMedium: base.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
      headlineSmall: base.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );
  }
}
