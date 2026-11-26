import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/primary_button.dart';
import '../../profile/controllers/profile_controller.dart';
import '../controllers/auth_controller.dart';

/// Wireframe 11. Shown once, after the first sign-in (FR-38).
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  bool _pushEnabled = true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final user = context.read<AuthController>().user;
    if (user == null) return;
    await context.read<ProfileController>().completeProfile(
          userId: user.id,
          name: _name.text,
          phone: _phone.text,
          pushEnabled: _pushEnabled,
        );
    // On success the router opens Home by itself.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = context.watch<AuthController>().user;
    final profile = context.watch<ProfileController>();
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text('Set up your profile', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text('Other students see this on your listings and requests.', style: theme.textTheme.bodyLarge),
              const SizedBox(height: 24),
              Center(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _name,
                  builder: (_, value, _) => InitialsAvatar(name: value.text, radius: 36),
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                validator: Validators.displayName,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  hintText: 'Arjun R.',
                  helperText: 'First name and last initial works well.',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: user?.email ?? '',
                readOnly: true,
                decoration: InputDecoration(
                  labelText: 'Northeastern email',
                  suffixIcon: Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified, size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 4),
                        Text('Verified', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                validator: Validators.optionalPhone,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  helperText: 'Hidden. Shared only if you choose to in a chat.',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Push alerts'),
                subtitle: const Text('Requests, offers, and deadlines'),
                value: _pushEnabled,
                onChanged: (value) => setState(() => _pushEnabled = value),
              ),
              if (profile.error != null) ...[
                const SizedBox(height: 8),
                Text(profile.error!.message, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 24),
              PrimaryButton(label: 'Continue', loading: profile.busy, onPressed: _continue),
              const SizedBox(height: 12),
              Text('You can change this later in Profile.', style: muted, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
