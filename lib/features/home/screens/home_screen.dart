import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../auth/controllers/auth_controller.dart';

/// Wireframe 02. Every handoff the user is part of, and buttons to start a new one (FR-3).
///
/// Handoff cards are added once the Handoff model and HandoffRepository exist
/// (address flow, US-2). Until then Home shows the empty state.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthController>().user;
    final name = user?.name ?? '';

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text('Hi, ${user?.firstName ?? ''}', style: theme.textTheme.headlineMedium),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'No handoffs yet',
                        style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Open profile',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => context.go(Routes.profile),
                    child: Padding(padding: const EdgeInsets.all(4), child: InitialsAvatar(name: name)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz, color: theme.colorScheme.primary, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "You're not part of a handoff yet. Start one below. "
                        'You can be moving out and moving in at the same time.',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Semantics(header: true, child: Text('Start a new handoff', style: theme.textTheme.titleLarge)),
            const SizedBox(height: 12),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _StartCard(
                    icon: Icons.outbox_outlined,
                    title: "I'm moving out",
                    subtitle: "List what you're leaving",
                    role: 'moving-out',
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _StartCard(
                    icon: Icons.move_to_inbox_outlined,
                    title: "I'm moving in",
                    subtitle: 'See items at your address',
                    role: 'moving-in',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              color: theme.colorScheme.primaryContainer,
              child: ListTile(
                leading: Icon(Icons.help_outline, color: theme.colorScheme.onPrimaryContainer),
                title: Text(
                  'New here? See how a handoff works in 4 steps.',
                  style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
                ),
                trailing: Icon(Icons.chevron_right, color: theme.colorScheme.onPrimaryContainer),
                onTap: () => context.push(Routes.help),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StartCard extends StatelessWidget {
  const _StartCard({required this.icon, required this.title, required this.subtitle, required this.role});

  final IconData icon;
  final String title;
  final String subtitle;
  final String role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('${Routes.newHandoff}?role=$role'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: theme.colorScheme.primary, semanticLabel: ''),
              const SizedBox(height: 12),
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}
