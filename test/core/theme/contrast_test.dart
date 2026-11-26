import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/theme/app_theme.dart';

/// WCAG 2.1 contrast ratio between two colors.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (light, dark) = la > lb ? (la, lb) : (lb, la);
  return (light + 0.05) / (dark + 0.05);
}

void main() {
  // NFR-6: 4.5:1 for normal text, 3:1 for icons and other UI parts, in both themes.
  for (final (name, s) in [('light', AppTheme.lightScheme), ('dark', AppTheme.darkScheme)]) {
    group('$name theme', () {
      final textPairs = <String, (Color, Color)>{
        'text on background': (s.onSurface, s.surface),
        'muted text on background': (s.onSurfaceVariant, s.surface),
        'text on card': (s.onSurface, s.surfaceContainer),
        'muted text on card': (s.onSurfaceVariant, s.surfaceContainer),
        'button text on primary': (s.onPrimary, s.primary),
        'primary text on background': (s.primary, s.surface),
        'primary text on card': (s.primary, s.surfaceContainer),
        'text on primary container': (s.onPrimaryContainer, s.primaryContainer),
        'text on warning container': (s.onTertiaryContainer, s.tertiaryContainer),
        'error text on background': (s.error, s.surface),
        'error text on card': (s.error, s.surfaceContainer),
        'text on error': (s.onError, s.error),
      };
      textPairs.forEach((label, pair) {
        test('$label is at least 4.5:1', () {
          expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
        });
      });

      test('outlines are at least 3:1 against background and cards', () {
        expect(contrast(s.outline, s.surface), greaterThanOrEqualTo(3.0));
        expect(contrast(s.outline, s.surfaceContainer), greaterThanOrEqualTo(3.0));
      });
    });
  }
}
