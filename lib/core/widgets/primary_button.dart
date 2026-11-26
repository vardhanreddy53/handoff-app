import 'package:flutter/material.dart';

/// The main action on a screen. Full width, at least 52 dp tall (NFR-6), and it
/// shows a spinner while [loading] so the user can't tap twice.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.loading = false});

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: loading ? null : onPressed,
      child: loading
          ? Semantics(
              label: '$label, in progress',
              child: SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: scheme.onSurfaceVariant),
              ),
            )
          : Text(label),
    );
  }
}
