import 'package:flutter/material.dart';

/// Stand-in for a screen that a later sprint will build, so every tab and button
/// leads somewhere in the meantime. Remove each use as the real screen lands.
class ComingSoonView extends StatelessWidget {
  const ComingSoonView({super.key, required this.title, this.showAppBar = true});

  final String title;
  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: showAppBar ? AppBar(title: Text(title)) : null,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!showAppBar) ...[
                  Text(title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 12),
                ],
                Icon(Icons.construction_outlined, size: 40, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(height: 12),
                Text(
                  'Coming soon. This part of Handoff is still being built.',
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
