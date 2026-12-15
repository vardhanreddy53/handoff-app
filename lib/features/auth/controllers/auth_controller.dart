import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/validators.dart';
import '../../../data/models/user.dart';
import '../../../services/auth_service.dart';

/// Where the user is in signing in. The router reads this to decide which screens are open.
enum AuthStatus {
  /// Still checking whether someone is signed in (app start).
  unknown,
  /// No one is signed in.
  signedOut,

  /// Signed in, but hasn't set a display name yet (FR-38).
  needsProfile,
  /// Signed in, with a display name set.
  signedIn,
}

/// Session state for the whole app, plus the sign-in actions (FR-1, FR-2, FR-4).
class AuthController extends ChangeNotifier {
  /// Creates the controller and starts listening for sign-in changes.
  /// [clock] lets tests fix "now".
  AuthController(this._auth, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _subscription = _auth.authChanges().listen(_onUser, onError: _onStreamError);
  }

  final AuthService _auth;
  final DateTime Function() _clock;
  late final StreamSubscription<User?> _subscription;

  /// Changes only when [status] changes, so the router doesn't re-run on every form update.
  final ValueNotifier<AuthStatus> statusListenable = ValueNotifier(AuthStatus.unknown);

  User? _user;
  String? _sentToEmail;
  DateTime? _sentAt;
  bool _busy = false;
  AppException? _error;

  /// The signed-in user, or null when no one is signed in.
  User? get user => _user;
  /// Where the user is in signing in. Same value as [statusListenable].
  AuthStatus get status => statusListenable.value;

  /// The email the last sign-in link and code went to.
  String? get sentToEmail => _sentToEmail;

  /// When the last email was sent, for the code expiry and resend timers.
  DateTime? get sentAt => _sentAt;
  /// True while an action is running. Another action is ignored until it ends.
  bool get busy => _busy;
  /// The last problem to show on screen, or null.
  AppException? get error => _error;

  /// Whether [link] is a sign-in link from the email.
  bool isSignInLink(String link) => _auth.isSignInLink(link);

  /// Sends the sign-in email. Returns true on success.
  Future<bool> sendLink(String email) => _run(() async {
        await _auth.sendSignInLink(email);
        _sentToEmail = Validators.normalizeEmail(email);
        _sentAt = _clock();
      });

  /// Signs in with the 6-digit [code] from the email (FR-2). Returns true on
  /// success. Fails with an error if no email was sent first.
  Future<bool> verifyCode(String code) {
    final email = _sentToEmail;
    if (email == null) {
      _error = const AppException('Enter your email first.', kind: AppErrorKind.validation);
      notifyListeners();
      return Future.value(false);
    }
    return _run(() => _auth.completeWithCode(email, code));
  }

  /// Signs in from the [link] in the email (FR-1). Returns true on success.
  /// It works only on the phone that asked for the link.
  Future<bool> finishWithLink(String link) => _run(() => _auth.completeWithLink(link));

  /// Signs the user out. On failure, [error] is set.
  Future<void> signOut() => _run(_auth.signOut);

  /// Deletes the user's account. Returns true on success.
  Future<bool> deleteAccount() => _run(_auth.deleteAccount);

  /// Remembers an email typed earlier, so "Edit" on the code screen can prefill it.
  Future<void> restorePendingEmail() async {
    _sentToEmail ??= await _auth.pendingEmail();
    notifyListeners();
  }

  /// Hides the last error, for example when a screen opens.
  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on AppException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void _onUser(User? user) {
    _user = user;
    if (user == null) {
      statusListenable.value = AuthStatus.signedOut;
    } else {
      statusListenable.value = user.profileComplete ? AuthStatus.signedIn : AuthStatus.needsProfile;
    }
    notifyListeners();
  }

  void _onStreamError(Object error) {
    _error = error is AppException ? error : AppException(AppException.generic.message, cause: error);
    _user = null;
    statusListenable.value = AuthStatus.signedOut;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    statusListenable.dispose();
    super.dispose();
  }
}
