import 'package:flutter/material.dart';

/// "How Handoff works" (FR-34), in short plain sentences (NFR-7).
/// Open from Sign in, Home, and Profile. Sprint 4 can add more detail per step.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const List<(String, String)> _steps = [
    (
      'Sign in with your Northeastern email',
      'We email you a link and a 6-digit code. There is no password.',
    ),
    (
      'Add your address, unit, and move date',
      'Moving out and moving in at the same time? Add both. You see everyone at the same address.',
    ),
    (
      'List or request items',
      'Moving out: take photos, check what the app fills in, and set your price. '
          'Moving in: browse your building, then buy at the price or offer a different one.',
    ),
    (
      'Pay and check on move-in day',
      'The seller may ask for a small advance. On move-in day, check each item against the photos, '
          'then pay the balance.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('How Handoff works')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final (index, step) in _steps.indexed) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    child: Text('${index + 1}', semanticsLabel: 'Step ${index + 1}'),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(step.$1, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(step.$2, style: theme.textTheme.bodyLarge),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
            Card(
              color: theme.colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Handoff never takes, holds, or refunds money. '
                  'You pay the other student directly with Venmo, Zelle, or cash.',
                  style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onTertiaryContainer),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
