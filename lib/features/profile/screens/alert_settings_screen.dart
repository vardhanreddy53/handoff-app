import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../data/models/user.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/profile_controller.dart';

/// Choose which push alerts to get (FR-4, FR-30). Each switch saves right away.
class AlertSettingsScreen extends StatelessWidget {
  const AlertSettingsScreen({super.key});

  Future<void> _save(BuildContext context, String userId, NotificationPreferences prefs) async {
    final profile = context.read<ProfileController>();
    final saved = await profile.updateAlertSettings(userId, prefs);
    if (!saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(profile.error?.message ?? 'We couldn\'t save that. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthController>().user;
    final busy = context.watch<ProfileController>().busy;
    if (user == null) return const Scaffold();
    final prefs = user.notificationPrefs;

    Widget toggle(String title, String subtitle, bool value, NotificationPreferences Function(bool) change) {
      final enabled = prefs.pushEnabled && !busy;
      return SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        title: Text(title),
        subtitle: Text(subtitle),
        value: value && prefs.pushEnabled,
        onChanged: enabled ? (v) => _save(context, user.id, change(v)) : null,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Alert settings')),
      body: SafeArea(
        child: ListView(
          children: [
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: const Text('Push alerts'),
              subtitle: const Text('Turn off to stop all push alerts. You can still see them in Alerts.'),
              value: prefs.pushEnabled,
              onChanged: busy ? null : (v) => _save(context, user.id, prefs.setPushEnabled(v)),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text(
                'Send me alerts for',
                style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            toggle('Requests and offers', 'New requests, offers, and counters', prefs.requestsAndOffers,
                (v) => prefs.copyWith(requestsAndOffers: v)),
            toggle('Deal updates', 'Accepted requests, advances, and move-in', prefs.dealUpdates,
                (v) => prefs.copyWith(dealUpdates: v)),
            toggle('Messages', 'New chat messages', prefs.messages, (v) => prefs.copyWith(messages: v)),
            toggle('Reminders', 'Deadlines, expiry, and move-in day', prefs.reminders,
                (v) => prefs.copyWith(reminders: v)),
          ],
        ),
      ),
    );
  }
}
