import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../data/models/handoff.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../chat/widgets/chat_inbox_button.dart';
import '../controllers/home_controller.dart';

/// Wireframe 02. Every handoff the user is part of, and buttons to start a new one (FR-3).
///
/// Needs a [HomeController] above it in the tree. Card stats ("2 bought",
/// "3 unsold") are added once deals and requests exist.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.now = DateTime.now});

  /// Injectable clock for tests.
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthController>().user;
    final home = context.watch<HomeController>();
    final count = home.handoffs.length;
    final subtitle = home.loading
        ? ''
        : count == 0
            ? 'No handoffs yet'
            : '$count ${count == 1 ? 'handoff' : 'handoffs'} in progress';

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
                        subtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                // Chats (FR-36), with the unread count.
                if (user != null) ChatInboxButton(key: ValueKey(user.id), userId: user.id),
                Semantics(
                  button: true,
                  label: 'Open profile',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => context.go(Routes.profile),
                    child: Padding(padding: const EdgeInsets.all(4), child: InitialsAvatar(name: user?.name ?? '')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (home.loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: CircularProgressIndicator()))
            else if (home.error != null)
              _ErrorCard(message: home.error!.message, onRetry: home.retry)
            else if (count == 0)
              const _EmptyCard()
            else
              for (final handoff in home.handoffs) ...[
                _HandoffCard(handoff: handoff, userTimeZone: user?.timeZone ?? '', now: now()),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 16),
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
                    role: HandoffRole.movingOut,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: _StartCard(
                    icon: Icons.move_to_inbox_outlined,
                    title: "I'm moving in",
                    subtitle: 'See items at your address',
                    role: HandoffRole.movingIn,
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

/// One handoff: role and date, address and unit, and how long until the move.
class _HandoffCard extends StatelessWidget {
  const _HandoffCard({required this.handoff, required this.userTimeZone, required this.now});

  final Handoff handoff;
  final String userTimeZone;
  final DateTime now;

  /// "Today", "Tomorrow", "In 5 days", or "Move day has passed".
  static String countdown(int days) => switch (days) {
        0 => 'Today',
        1 => 'Tomorrow',
        < 0 => 'Move day has passed',
        _ => 'In $days days',
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final movingOut = handoff.isMovingOut;
    final role = movingOut ? 'Moving out' : 'Moving in';
    final date = TimeFormatter.formatBostonDate(handoff.moveDate);
    final days = handoff.daysUntilMove(now);
    final place = [handoff.addressLabel, handoff.unitLabel].where((p) => p.isNotEmpty).join(', ');
    final expiringSoon = movingOut && days >= 0 && days <= 3;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(Routes.myItems),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$role, $date',
                      style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                    ),
                  ),
                  Text(
                    countdown(days),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(place, style: theme.textTheme.titleMedium),
              if (movingOut) ...[
                const SizedBox(height: 4),
                // NFR-8: move-out time in Boston, plus the user's own time when it differs.
                Text(
                  'Moves out ${TimeFormatter.formatDual(handoff.moveDate, userTimeZone)}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
              if (expiringSoon) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    days == 0
                        ? 'Unsold items expire today'
                        : 'Unsold items expire in $days ${days == 1 ? 'day' : 'days'}',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onTertiaryContainer),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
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
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: const Text('Try again')),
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
  final HandoffRole role;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('${Routes.newHandoff}?role=${role.routeParam}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Icon(icon, color: theme.colorScheme.primary)),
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
