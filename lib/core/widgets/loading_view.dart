import 'package:flutter/material.dart';

/// Centered spinner with an optional message, used while a screen loads.
class LoadingView extends StatelessWidget {
  /// Creates the spinner, with an optional [message].
  const LoadingView({super.key, this.message});

  /// Text shown under the spinner. When it is null, screen readers hear "Loading".
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        liveRegion: true,
        label: message ?? 'Loading',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (message != null) ...[
              const SizedBox(height: 16),
              Text(message!, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}
