import 'package:flutter/material.dart';

/// Color tokens from the hi-fi wireframes. Every text/background pair used here
/// meets WCAG 2.1 AA in both themes (NFR-6); test/core/theme/contrast_test.dart checks it.
abstract final class AppColors {
  // Light theme
  /// Main green for filled buttons, links, and the focused field border in the light theme.
  static const Color lightPrimary = Color(0xFF1E5B45);
  /// Text and icons on the main green in the light theme.
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  /// Pale green behind avatars, photo placeholders, and highlighted cards in the light theme.
  static const Color lightPrimaryContainer = Color(0xFFDCEFE6);
  /// Text and icons on the pale green in the light theme.
  static const Color lightOnPrimaryContainer = Color(0xFF0F3B2C);
  /// Screen and app bar background in the light theme.
  static const Color lightBackground = Color(0xFFF6F3EC);
  /// Background of cards, text fields, and the tab bar in the light theme.
  static const Color lightCard = Color(0xFFFFFFFF);
  /// Main text color in the light theme.
  static const Color lightOnSurface = Color(0xFF1A1F1C);
  /// Secondary text and list icons in the light theme.
  static const Color lightOnSurfaceVariant = Color(0xFF545C57);
  /// Borders of cards, text fields, and outlined buttons in the light theme.
  static const Color lightOutline = Color(0xFF7A827D);
  /// Error text, error icons, and the border of a field with an error in the light theme.
  static const Color lightError = Color(0xFFB3261E);
  /// Text and icons on the error color in the light theme.
  static const Color lightOnError = Color(0xFFFFFFFF);
  /// Yellow background of warnings and "Not sure" labels in the light theme.
  static const Color lightWarningContainer = Color(0xFFFFF1C2);
  /// Text and icons on the yellow warning background in the light theme.
  static const Color lightOnWarningContainer = Color(0xFF4D3D00);

  // Dark theme
  /// Main green for filled buttons, links, and the focused field border in the dark theme.
  static const Color darkPrimary = Color(0xFF7FD1AE);
  /// Text and icons on the main green in the dark theme.
  static const Color darkOnPrimary = Color(0xFF0B2A1F);
  /// Dark green behind avatars, photo placeholders, and highlighted cards in the dark theme.
  static const Color darkPrimaryContainer = Color(0xFF1F4A3A);
  /// Text and icons on [darkPrimaryContainer] in the dark theme.
  static const Color darkOnPrimaryContainer = Color(0xFFCDEFE0);
  /// Screen and app bar background in the dark theme.
  static const Color darkBackground = Color(0xFF121413);
  /// Background of cards, text fields, and the tab bar in the dark theme.
  static const Color darkCard = Color(0xFF1C201E);
  /// Main text color in the dark theme.
  static const Color darkOnSurface = Color(0xFFE6EAE8);
  /// Secondary text and list icons in the dark theme.
  static const Color darkOnSurfaceVariant = Color(0xFFA8B1AC);
  /// Borders of cards, text fields, and outlined buttons in the dark theme.
  static const Color darkOutline = Color(0xFF7E8883);
  /// Error text, error icons, and the border of a field with an error in the dark theme.
  static const Color darkError = Color(0xFFF2B8B5);
  /// Text and icons on the error color in the dark theme.
  static const Color darkOnError = Color(0xFF601410);
  /// Dark yellow background of warnings and "Not sure" labels in the dark theme.
  static const Color darkWarningContainer = Color(0xFF3D3200);
  /// Text and icons on [darkWarningContainer] in the dark theme.
  static const Color darkOnWarningContainer = Color(0xFFFFE08A);
}
