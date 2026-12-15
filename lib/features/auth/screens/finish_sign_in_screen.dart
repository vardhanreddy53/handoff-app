import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/error_retry_view.dart';
import '../../../core/widgets/loading_view.dart';
import '../controllers/auth_controller.dart';

/// Opens when the user taps the sign-in link in the email (FR-1). Signs them in
/// and lets the router move on, or explains what to do if the link can't be used.
class FinishSignInScreen extends StatefulWidget {
  /// Creates the screen that signs in with [link].
  const FinishSignInScreen({super.key, required this.link});

  /// The sign-in link from the email that opened the app.
  final String link;

  @override
  State<FinishSignInScreen> createState() => _FinishSignInScreenState();
}

class _FinishSignInScreenState extends State<FinishSignInScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
  }

  Future<void> _finish() async {
    setState(() => _failed = false);
    final auth = context.read<AuthController>();
    final ok = await auth.finishWithLink(widget.link);
    if (!ok && mounted) {
      await auth.restorePendingEmail();
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final error = auth.error;
    return Scaffold(
      body: SafeArea(
        child: !_failed
            ? const LoadingView(message: 'Signing you in…')
            : ErrorRetryView(
                message: error?.message ?? 'We couldn\'t sign you in with this link.',
                onRetry: (error?.canRetry ?? false) ? _finish : null,
                secondaryAction: TextButton(
                  onPressed: () => context.go(auth.sentToEmail != null ? Routes.enterCode : Routes.signIn),
                  child: Text(auth.sentToEmail != null ? 'Type the code instead' : 'Back to sign in'),
                ),
              ),
      ),
    );
  }
}
