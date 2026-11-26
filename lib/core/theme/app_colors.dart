import 'package:flutter/material.dart';

/// Color tokens from the hi-fi wireframes. Every text/background pair used here
/// meets WCAG 2.1 AA in both themes (NFR-6); test/core/theme/contrast_test.dart checks it.
abstract final class AppColors {
  // Light theme
  static const Color lightPrimary = Color(0xFF1E5B45);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFDCEFE6);
  static const Color lightOnPrimaryContainer = Color(0xFF0F3B2C);
  static const Color lightBackground = Color(0xFFF6F3EC);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightOnSurface = Color(0xFF1A1F1C);
  static const Color lightOnSurfaceVariant = Color(0xFF545C57);
  static const Color lightOutline = Color(0xFF7A827D);
  static const Color lightError = Color(0xFFB3261E);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightWarningContainer = Color(0xFFFFF1C2);
  static const Color lightOnWarningContainer = Color(0xFF4D3D00);

  // Dark theme
  static const Color darkPrimary = Color(0xFF7FD1AE);
  static const Color darkOnPrimary = Color(0xFF0B2A1F);
  static const Color darkPrimaryContainer = Color(0xFF1F4A3A);
  static const Color darkOnPrimaryContainer = Color(0xFFCDEFE0);
  static const Color darkBackground = Color(0xFF121413);
  static const Color darkCard = Color(0xFF1C201E);
  static const Color darkOnSurface = Color(0xFFE6EAE8);
  static const Color darkOnSurfaceVariant = Color(0xFFA8B1AC);
  static const Color darkOutline = Color(0xFF7E8883);
  static const Color darkError = Color(0xFFF2B8B5);
  static const Color darkOnError = Color(0xFF601410);
  static const Color darkWarningContainer = Color(0xFF3D3200);
  static const Color darkOnWarningContainer = Color(0xFFFFE08A);
}
