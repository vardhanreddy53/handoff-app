import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/primary_button.dart';
import '../controllers/auth_controller.dart';

/// Wireframe 10. Shown after the email is sent. The link in the email signs the
/// user in by itself; this screen is for typing the 6-digit code instead (FR-2).
class EnterCodeScreen extends StatefulWidget {
  /// Creates the code screen. Pass [now] in tests to fix the time.
  const EnterCodeScreen({super.key, this.now = DateTime.now});

  /// Injectable clock for tests.
  final DateTime Function() now;

  @override
  State<EnterCodeScreen> createState() => _EnterCodeScreenState();
}

class _EnterCodeScreenState extends State<EnterCodeScreen> {
  final TextEditingController _code = TextEditingController();
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<AuthController>().clearError());
  }

  @override
  void dispose() {
    _ticker.cancel();
    _code.dispose();
    super.dispose();
  }

  Duration _remaining(DateTime? sentAt, Duration lifetime) {
    if (sentAt == null) return Duration.zero;
    final left = sentAt.add(lifetime).difference(widget.now());
    return left.isNegative ? Duration.zero : left;
  }

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    await context.read<AuthController>().verifyCode(_code.text);
    // On success the router moves on by itself (profile setup or Home).
  }

  Future<void> _resend(String email) async {
    _code.clear();
    final auth = context.read<AuthController>();
    final sent = await auth.sendLink(email);
    if (sent && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('We sent a new email.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthController>();
    final email = auth.sentToEmail;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    if (email == null) {
      // Opened without sending an email first (for example after a restart).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(Routes.signIn);
      });
      return const Scaffold();
    }

    final expiresIn = _remaining(auth.sentAt, AppConstants.signInLinkLifetime);
    final resendIn = _remaining(auth.sentAt, AppConstants.resendCooldown);
    final expired = expiresIn == Duration.zero;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            Text('Enter your code', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'We emailed a sign-in link and a ${AppConstants.signInCodeLength}-digit code. '
              'Opened the email on another device? Type the code here.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            Card(
              child: ListTile(
                title: Text(email),
                trailing: TextButton(onPressed: () => context.pop(), child: const Text('Edit')),
              ),
            ),
            const SizedBox(height: 20),
            _CodeField(
              controller: _code,
              errorText: auth.error?.message,
              onChanged: (_) {
                auth.clearError();
                setState(() {});
              },
              onCompleted: (_) => _verify(),
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: expired,
              child: Text(
                expired ? 'This code has expired. Ask for a new one below.' : 'Code expires in ${_clock(expiresIn)}',
                style: expired ? theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error) : muted,
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Sign in',
              loading: auth.busy,
              onPressed: _code.text.length == AppConstants.signInCodeLength && !expired ? _verify : null,
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: resendIn == Duration.zero && !auth.busy ? () => _resend(email) : null,
                child: Text(resendIn == Duration.zero ? 'Resend code' : 'Resend code in ${_clock(resendIn)}'),
              ),
            ),
            const SizedBox(height: 8),
            Text('The link and the code both work. Use whichever is easier.', style: muted, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Six boxes on screen, one real text field underneath, so the code can be
/// pasted, autofilled from the email, and read by screen readers.
class _CodeField extends StatelessWidget {
  const _CodeField({required this.controller, required this.onChanged, required this.onCompleted, this.errorText});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onCompleted;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const length = AppConstants.signInCodeLength;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            ExcludeSemantics(
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) => Row(
                  children: List.generate(length, (i) {
                    final digit = i < value.text.length ? value.text[i] : '';
                    final active = i == value.text.length;
                    return Expanded(
                      child: Container(
                        height: 56,
                        margin: EdgeInsets.only(right: i == length - 1 ? 0 : 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: errorText != null
                                ? theme.colorScheme.error
                                : active
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outline,
                            width: active || errorText != null ? 2 : 1,
                          ),
                        ),
                        child: Text(digit, style: theme.textTheme.headlineSmall),
                      ),
                    );
                  }),
                ),
              ),
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(length),
                  ],
                  showCursor: false,
                  enableInteractiveSelection: false,
                  decoration: const InputDecoration(
                    labelText: '$length-digit code',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  onChanged: (value) {
                    onChanged(value);
                    if (value.length == length) onCompleted(value);
                  },
                ),
              ),
            ),
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(errorText!, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)),
          ),
        ],
      ],
    );
  }
}
