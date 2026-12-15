import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/app_exception.dart';

/// The signed-in Firebase account: just the id and email. The full profile is a `User`.
class AuthAccount {
  /// Creates an account with its Firebase id and email.
  const AuthAccount({required this.uid, required this.email});

  /// The Firebase user id. The User document uses the same id.
  final String uid;
  /// The Northeastern email the user signed in with.
  final String email;
}

/// Wraps Firebase Authentication and the sign-in Cloud Functions, so AuthService
/// can be tested with a Mockito mock instead of a real backend (NFR-15).
///
/// Every method throws [AppException] with a plain message on failure.
abstract interface class AuthGateway {
  /// Emits the signed-in account each time it changes, or null after sign-out.
  Stream<AuthAccount?> accountChanges();
  /// The signed-in account right now, or null when signed out.
  AuthAccount? get currentAccount;

  /// Asks the `sendSignInEmail` Cloud Function to email a sign-in link and a 6-digit code (FR-1, FR-2).
  Future<void> requestSignInEmail(String email);

  /// True if [link] is a sign-in link from the email (FR-1).
  bool isSignInLink(String link);
  /// Signs in with the link from the email. [email] must be the address the link was sent to.
  Future<AuthAccount> signInWithLink({required String email, required String link});

  /// Checks the code with the `verifySignInCode` Cloud Function, then signs in with the token it returns.
  Future<AuthAccount> signInWithCode({required String email, required String code});

  /// Signs the user out on this phone.
  Future<void> signOut();
  /// Deletes the signed-in Firebase account. A Cloud Function then removes the user's data.
  Future<void> deleteAccount();

  /// The email a link was sent to, remembered on this phone. Firebase needs it to finish a link sign-in.
  Future<void> savePendingEmail(String email);
  /// Reads the email saved by [savePendingEmail], or null if there is none.
  Future<String?> readPendingEmail();
  /// Forgets the saved email, for example after sign-in finishes.
  Future<void> clearPendingEmail();
}

/// [AuthGateway] on Firebase Authentication and Cloud Functions. The pending
/// email is kept in shared preferences on the phone.
class FirebaseAuthGateway implements AuthGateway {
  /// Creates the gateway. [preferences] can be replaced in tests.
  FirebaseAuthGateway({
    required this._auth,
    required this._functions,
    SharedPreferencesAsync? preferences,
  }) : _preferences = preferences ?? SharedPreferencesAsync();

  static const String _pendingEmailKey = 'auth.pendingEmail';

  final fb.FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final SharedPreferencesAsync _preferences;

  @override
  Stream<AuthAccount?> accountChanges() => _auth.authStateChanges().map(_toAccount);

  @override
  AuthAccount? get currentAccount => _toAccount(_auth.currentUser);

  @override
  Future<void> requestSignInEmail(String email) async {
    try {
      await _functions.httpsCallable('sendSignInEmail').call<void>({'email': email});
    } on FirebaseFunctionsException catch (e) {
      throw _fromFunctions(e);
    }
  }

  @override
  bool isSignInLink(String link) => _auth.isSignInWithEmailLink(link);

  @override
  Future<AuthAccount> signInWithLink({required String email, required String link}) async {
    try {
      final credential = await _auth.signInWithEmailLink(email: email, emailLink: link);
      return _requireAccount(credential.user);
    } on fb.FirebaseAuthException catch (e) {
      throw _fromAuth(e);
    }
  }

  @override
  Future<AuthAccount> signInWithCode({required String email, required String code}) async {
    try {
      final result = await _functions.httpsCallable('verifySignInCode').call({'email': email, 'code': code});
      final data = result.data;
      final token = data is Map ? data['token'] as String? : null;
      if (token == null) throw AppException.generic;
      final credential = await _auth.signInWithCustomToken(token);
      return _requireAccount(credential.user);
    } on FirebaseFunctionsException catch (e) {
      throw _fromFunctions(e);
    } on fb.FirebaseAuthException catch (e) {
      throw _fromAuth(e);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      // A Cloud Function (cleanUpDeletedUser) removes the user's Firestore documents.
      await user.delete();
    } on fb.FirebaseAuthException catch (e) {
      throw _fromAuth(e);
    }
  }

  @override
  Future<void> savePendingEmail(String email) => _preferences.setString(_pendingEmailKey, email);

  @override
  Future<String?> readPendingEmail() => _preferences.getString(_pendingEmailKey);

  @override
  Future<void> clearPendingEmail() => _preferences.remove(_pendingEmailKey);

  static AuthAccount? _toAccount(fb.User? user) {
    final email = user?.email;
    if (user == null || email == null) return null;
    return AuthAccount(uid: user.uid, email: email);
  }

  static AuthAccount _requireAccount(fb.User? user) => _toAccount(user) ?? (throw AppException.generic);

  static AppException _fromAuth(fb.FirebaseAuthException e) {
    switch (e.code) {
      case 'network-request-failed':
        return AppException('No connection. Check your internet and try again.', kind: AppErrorKind.network, cause: e);
      case 'expired-action-code':
      case 'invalid-action-code':
        return AppException(
          'This sign-in link has expired or was already used. Ask for a new email.',
          kind: AppErrorKind.auth,
          cause: e,
        );
      case 'invalid-email':
        return AppException('This link was sent to a different email.', kind: AppErrorKind.auth, cause: e);
      case 'user-disabled':
        return AppException('This account has been turned off.', kind: AppErrorKind.permission, cause: e);
      case 'requires-recent-login':
        return AppException(
          'For your safety, sign out, sign in again, and then delete your account.',
          kind: AppErrorKind.auth,
          cause: e,
        );
      default:
        return AppException(AppException.generic.message, cause: e);
    }
  }

  /// The Cloud Functions already return plain messages for expected errors.
  static AppException _fromFunctions(FirebaseFunctionsException e) {
    final message = e.message;
    switch (e.code) {
      case 'unavailable':
      case 'deadline-exceeded':
        return AppException('No connection. Check your internet and try again.', kind: AppErrorKind.network, cause: e);
      case 'invalid-argument':
      case 'failed-precondition':
      case 'resource-exhausted':
      case 'not-found':
        return AppException(message ?? AppException.generic.message, kind: AppErrorKind.validation, cause: e);
      default:
        return AppException(AppException.generic.message, cause: e);
    }
  }
}
