import 'package:flutter/material.dart';

/// Shows what went wrong and a way forward (NFR-10). Pass [onRetry] only when
/// trying again can help; [secondaryAction] offers another path.
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
    this.secondaryAction,
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;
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
