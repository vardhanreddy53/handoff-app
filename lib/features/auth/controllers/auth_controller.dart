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
  signedOut,

  /// Signed in, but hasn't set a display name yet (FR-38).
  needsProfile,
  signedIn,
}

/// Session state for the whole app, plus the sign-in actions (FR-1, FR-2, FR-4).
class AuthController extends ChangeNotifier {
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

  User? get user => _user;
  AuthStatus get status => statusListenable.value;

  /// The email the last sign-in link and code went to.
  String? get sentToEmail => _sentToEmail;

  /// When the last email was sent, for the code expiry and resend timers.
  DateTime? get sentAt => _sentAt;
  bool get busy => _busy;
  AppException? get error => _error;

  bool isSignInLink(String link) => _auth.isSignInLink(link);

  /// Sends the sign-in email. Returns true on success.
  Future<bool> sendLink(String email) => _run(() async {
        await _auth.sendSignInLink(email);
        _sentToEmail = Validators.normalizeEmail(email);
        _sentAt = _clock();
      });

  Future<bool> verifyCode(String code) {
    final email = _sentToEmail;
    if (email == null) {
      _error = const AppException('Enter your email first.', kind: AppErrorKind.validation);
      notifyListeners();
      return Future.value(false);
    }
    return _run(() => _auth.completeWithCode(email, code));
  }

  Future<bool> finishWithLink(String link) => _run(() => _auth.completeWithLink(link));

  Future<void> signOut() => _run(_auth.signOut);

  Future<bool> deleteAccount() => _run(_auth.deleteAccount);

  /// Remembers an email typed earlier, so "Edit" on the code screen can prefill it.
  Future<void> restorePendingEmail() async {
    _sentToEmail ??= await _auth.pendingEmail();
    notifyListeners();
  }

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
