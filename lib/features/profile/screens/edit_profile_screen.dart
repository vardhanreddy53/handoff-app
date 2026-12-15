import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/validators.dart';
import '../../../core/widgets/primary_button.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/profile_controller.dart';

/// Edit name and phone (FR-4). Photos come later, with PhotoStorage.
class EditProfileScreen extends StatefulWidget {
  /// Creates the edit profile screen.
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user;
    _name = TextEditingController(text: user?.name ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<ProfileController>().clearError());
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final user = context.read<AuthController>().user;
    if (user == null) return;
    final saved = await context
        .read<ProfileController>()
        .updateProfile(userId: user.id, name: _name.text, phone: _phone.text);
    if (saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved.')));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = context.watch<ProfileController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                validator: Validators.displayName,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  helperText: 'First name and last initial works well.',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                validator: Validators.optionalPhone,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  helperText: 'Hidden. Shared only if you choose to in a chat.',
                ),
              ),
              if (profile.error != null) ...[
                const SizedBox(height: 12),
                Text(profile.error!.message, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: 24),
              PrimaryButton(label: 'Save', loading: profile.busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
