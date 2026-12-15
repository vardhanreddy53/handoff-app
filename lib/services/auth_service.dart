import 'dart:async';

import '../core/constants/app_constants.dart';
import '../core/errors/app_exception.dart';
import '../core/utils/device_time_zone.dart';
import '../core/utils/validators.dart';
import '../data/models/user.dart';
import '../data/repositories/auth_gateway.dart';
import '../data/repositories/user_repository.dart';

/// Email-link sign-in and the 6-digit code (FR-1, FR-2), plus sign-out and
/// account deletion from Profile (FR-4).
class AuthService {
  /// Creates the service with the auth gateway and the user repository.
  ///
  /// [clock] and [localTimeZone] can be replaced in tests.
  AuthService({
    required this._gateway,
    required this._users,
    DateTime Function()? clock,
    Future<String> Function()? localTimeZone,
  })  : _clock = clock ?? DateTime.now,
        _localTimeZone = localTimeZone ?? deviceTimeZone;

  /// How long the sign-in link and code in the email stay valid.
  static const Duration linkLifetime = AppConstants.signInLinkLifetime;

  final AuthGateway _gateway;
  final UserRepository _users;
  final DateTime Function() _clock;

  /// The phone's IANA time zone, saved on the user so dates can be shown in
  /// Boston time and "your time" (NFR-8).
  final Future<String> Function() _localTimeZone;

  /// Setup already running for an account, by uid. Signing in starts it twice
  /// at once (the sign-in itself and [authChanges]); without sharing, both see
  /// no User document, both create one, and the second write is refused.
  final Map<String, Future<User>> _ensuring = {};

  /// The signed-in user's id, or null when signed out.
  String? get currentUserId => _gateway.currentAccount?.uid;

  /// Emails a sign-in link and code. Rejects non-Northeastern emails before
  /// anything is sent (US-1).
  Future<void> sendSignInLink(String email) async {
    final normalized = Validators.normalizeEmail(email);
    final error = Validators.northeasternEmail(normalized);
    if (error != null) throw AppException(error, kind: AppErrorKind.validation);
    await _gateway.savePendingEmail(normalized);
    await _gateway.requestSignInEmail(normalized);
  }

  /// True if [link] is a sign-in link from the email (FR-1).
  bool isSignInLink(String link) => _gateway.isSignInLink(link);

  /// The email a link was last sent to from this phone, if any.
  Future<String?> pendingEmail() => _gateway.readPendingEmail();

  /// Finishes sign-in from the link in the email. Works only on the phone that
  /// asked for the link; anywhere else, the user types the code instead.
  Future<User> completeWithLink(String link) async {
    final email = await _gateway.readPendingEmail();
    if (email == null) {
      throw const AppException(
        'Open the link on the phone where you asked for it, or type the 6-digit code instead.',
        kind: AppErrorKind.auth,
      );
    }
    final account = await _gateway.signInWithLink(email: email, link: link);
    await _gateway.clearPendingEmail();
    return _ensureUser(account);
  }

  /// Finishes sign-in with the 6-digit code, for users who opened the email on another device (FR-2).
  Future<User> completeWithCode(String email, String code) async {
    final trimmedCode = code.trim();
    final error = Validators.signInCode(trimmedCode);
    if (error != null) throw AppException(error, kind: AppErrorKind.validation);
    final account = await _gateway.signInWithCode(email: Validators.normalizeEmail(email), code: trimmedCode);
    await _gateway.clearPendingEmail();
    return _ensureUser(account);
  }

  /// The signed-in user's profile, kept up to date. Emits null when signed out.
  ///
  /// A new account gets its User document here, so it exists however the user signed in.
  Stream<User?> authChanges() {
    late final StreamController<User?> controller;
    StreamSubscription<AuthAccount?>? accountSub;
    StreamSubscription<User?>? userSub;
    var generation = 0;

    Future<void> onAccount(AuthAccount? account) async {
      final current = ++generation;
      final previous = userSub;
      userSub = null;
      await previous?.cancel();
      if (current != generation) return; // A newer sign-in event arrived meanwhile.
      if (account == null) {
        controller.add(null);
        return;
      }
      try {
        await _ensureUser(account);
      } catch (error, stack) {
        if (current == generation) controller.addError(error, stack);
        return;
      }
      if (current != generation) return; // Signed out or switched accounts meanwhile.
      userSub = _users.watchById(account.uid).listen(controller.add, onError: controller.addError);
    }

    controller = StreamController<User?>(
      onListen: () => accountSub = _gateway.accountChanges().listen(onAccount, onError: controller.addError),
      onCancel: () async {
        generation++;
        await userSub?.cancel();
        await accountSub?.cancel();
      },
    );
    return controller.stream;
  }

  /// Signs the user out on this phone.
  Future<void> signOut() => _gateway.signOut();

  /// Deletes the sign-in account. The `cleanUpDeletedUser` Cloud Function then
  /// removes the user's Firestore documents.
  Future<void> deleteAccount() => _gateway.deleteAccount();

  /// Creates the User document the first time, and keeps its time zone current,
  /// for example after an incoming student flies to Boston. Calls for the same
  /// account while one is running share it.
  Future<User> _ensureUser(AuthAccount account) =>
      _ensuring[account.uid] ??= _createOrRefreshUser(account).whenComplete(() {
        // A block, not `=>`: remove() returns this same future, and
        // whenComplete would wait for it, forever.
        _ensuring.remove(account.uid);
      });

  Future<User> _createOrRefreshUser(AuthAccount account) async {
    final zone = await _localTimeZone();
    final existing = await _users.getById(account.uid);
    if (existing != null) {
      if (zone.isNotEmpty && existing.timeZone != zone) {
        existing.timeZone = zone;
        await _users.update(existing);
      }
      return existing;
    }
    final now = _clock().toUtc();
    final user = User(
      id: account.uid,
      email: Validators.normalizeEmail(account.email),
      emailVerified: true,
      timeZone: zone,
      createdAt: now,
      lastActiveAt: now,
    );
    await _users.create(user);
    return user;
  }
}
