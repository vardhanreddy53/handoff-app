import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../auth/controllers/auth_controller.dart';

/// Profile tab (FR-4): edit profile, History, help, sign out, delete account.
class ProfileScreen extends StatelessWidget {
  /// Creates the Profile tab.
  const ProfileScreen({super.key});

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This removes your profile and signs you out on every device. It can\'t be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final auth = context.read<AuthController>();
    final deleted = await auth.deleteAccount();
    if (!deleted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(auth.error?.message ?? 'We couldn\'t delete your account. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthController>();
    final user = auth.user;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  InitialsAvatar(name: user?.name ?? '', radius: 32),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text(user?.name ?? '', style: theme.textTheme.titleLarge)),
                        const SizedBox(height: 4),
                        Text(user?.email ?? '', style: theme.textTheme.bodyMedium),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.verified, size: 16, color: theme.colorScheme.primary),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Verified Northeastern',
                                style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            _Row(icon: Icons.edit_outlined, label: 'Edit profile', onTap: () => context.push(Routes.editProfile)),
            _Row(icon: Icons.history, label: 'History', onTap: () => context.push(Routes.history)),
            _Row(
              icon: Icons.dark_mode_outlined,
              label: 'Appearance',
              trailingText: ThemeController.label(context.watch<ThemeController>().mode),
              onTap: () => _chooseAppearance(context),
            ),
            _Row(icon: Icons.help_outline, label: 'How Handoff works', onTap: () => context.push(Routes.help)),
            const Divider(),
            _Row(
              icon: Icons.logout,
              label: 'Sign out',
              showChevron: false,
              onTap: auth.busy ? null : () => context.read<AuthController>().signOut(),
            ),
            _Row(
              icon: Icons.delete_outline,
              label: 'Delete account',
              color: theme.colorScheme.error,
              showChevron: false,
              onTap: auth.busy ? null : () => _confirmDelete(context),
            ),
          ],
        ),
      ),
    );
  }
}

/// System, Light, or Dark (NFR-6). Applies as soon as it's picked.
Future<void> _chooseAppearance(BuildContext context) async {
  final themes = context.read<ThemeController>();
  final picked = await showModalBottomSheet<ThemeMode>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: RadioGroup<ThemeMode>(
        groupValue: themes.mode,
        onChanged: (m) => Navigator.pop(context, m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text('Appearance', style: Theme.of(context).textTheme.titleLarge)),
            const RadioListTile<ThemeMode>(
              value: ThemeMode.system,
              title: Text('System'),
              subtitle: Text("Match your phone's setting"),
            ),
            const RadioListTile<ThemeMode>(value: ThemeMode.light, title: Text('Light')),
            const RadioListTile<ThemeMode>(value: ThemeMode.dark, title: Text('Dark')),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
  if (picked != null) await themes.setMode(picked);
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.showChevron = true,
    this.trailingText,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool showChevron;

  /// The current value, shown before the chevron, like "System".
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Icon(icon, color: color),
      title: Text(label, style: color == null ? null : TextStyle(color: color)),
      trailing: showChevron
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (trailingText != null)
                  Text(trailingText!, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const Icon(Icons.chevron_right),
              ],
            )
          : null,
      onTap: onTap,
    );
  }
}
