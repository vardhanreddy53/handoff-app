import 'package:flutter/material.dart';

/// Shows what went wrong and a way forward (NFR-10). Pass [onRetry] only when
/// trying again can help; [secondaryAction] offers another path.
class ErrorRetryView extends StatelessWidget {
  /// Creates the view with the [message] to show and optional actions.
  const ErrorRetryView({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
    this.secondaryAction,
  });

  /// The error text shown to the user.
  final String message;
  /// Called when the user taps the retry button. Null hides the button.
  final VoidCallback? onRetry;
  /// The text on the retry button.
  final String retryLabel;
  /// Another action shown under the retry button, for example a link to go back.
  final Widget? secondaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 40, color: theme.colorScheme.error, semanticLabel: 'Error'),
            const SizedBox(height: 12),
            Text(message, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onRetry, child: Text(retryLabel)),
            ],
            if (secondaryAction != null) ...[const SizedBox(height: 8), secondaryAction!],
          ],
        ),
      ),
    );
  }
}
