import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/primary_button.dart';
import '../controllers/auth_controller.dart';

/// Wireframe 01. One screen for new and returning users (FR-1).
///
/// The user types only their username; "@northeastern.edu" is fixed after the
/// field, so no other email domain can be entered (US-1).
class SignInScreen extends StatefulWidget {
  /// Creates the sign-in screen.
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final TextEditingController _username;

  /// If the full email is pasted or autofilled, keep only the username.
  static final TextInputFormatter _stripDomain = TextInputFormatter.withFunction((oldValue, newValue) {
    final username = Validators.usernameFromEmail(newValue.text);
    if (username == newValue.text) return newValue;
    return TextEditingValue(text: username, selection: TextSelection.collapsed(offset: username.length));
  });

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthController>();
    _username = TextEditingController(text: Validators.usernameFromEmail(auth.sentToEmail ?? ''));
    WidgetsBinding.instance.addPostFrameCallback((_) => auth.clearError());
  }

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  bool get _isValid => Validators.northeasternUsername(_username.text) == null;

  /// Shown as soon as the username can't be right, for example when it contains "@".
  String? get _inlineError => _username.text.isEmpty ? null : Validators.northeasternUsername(_username.text);

  Future<void> _submit() async {
    if (!_isValid) return;
    final auth = context.read<AuthController>();
    final sent = await auth.sendLink(Validators.emailFromUsername(_username.text));
    if (sent && mounted) context.push(Routes.enterCode);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthController>();

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    const _Illustration(),
                    const SizedBox(height: 28),
                    Text('Handoff', style: theme.textTheme.displaySmall, textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    Text(
                      "Pass your room on to the next tenant. Buy what's already in your building.",
                      style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    TextField(
                      controller: _username,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.send,
                      inputFormatters: [_stripDomain],
                      onChanged: (_) {
                        auth.clearError();
                        setState(() {});
                      },
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Northeastern email',
                        hintText: 'username',
                        // Always visible (suffixText only shows once the field is focused),
                        // so it's clear the domain is already filled in.
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        suffixIcon: Padding(
                          padding: const EdgeInsetsDirectional.only(start: 4, end: 16),
                          child: Text(
                            Validators.emailSuffix,
                            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ),
                        suffixIconConstraints: const BoxConstraints(),
                        errorText: _inlineError ?? auth.error?.message,
                      ),
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Email me a sign-in link',
                      loading: auth.busy,
                      onPressed: _isValid ? _submit : null,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "New or returning, it's the same link.",
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      textAlign: TextAlign.center,
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => context.push(Routes.help),
                      child: const Text('How Handoff works'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tile(IconData icon, {double size = 72}) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: scheme.surfaceContainer, borderRadius: BorderRadius.circular(16)),
          child: Icon(icon, color: scheme.primary, size: size * 0.45),
        );
    return ExcludeSemantics(
      child: Container(
        height: 150,
        decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(24)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            tile(Icons.light_outlined, size: 60),
            const SizedBox(width: 12),
            tile(Icons.weekend_outlined, size: 84),
            const SizedBox(width: 12),
            tile(Icons.bed_outlined, size: 60),
          ],
        ),
      ),
    );
  }
}
