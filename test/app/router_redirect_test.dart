import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/app/router.dart';
import 'package:handoff/app/routes.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';

String? redirect(AuthStatus status, String location, {bool isLink = false}) =>
    authRedirect(status: status, uri: Uri.parse(location), isSignInLink: (_) => isLink);

void main() {
  test('waits on the splash screen until the session is known', () {
    expect(redirect(AuthStatus.unknown, Routes.home), Routes.splash);
    expect(redirect(AuthStatus.unknown, Routes.splash), isNull);
  });

  test('signed-out users only reach sign-in screens and help (US-1)', () {
    expect(redirect(AuthStatus.signedOut, Routes.home), Routes.signIn);
    expect(redirect(AuthStatus.signedOut, Routes.profile), Routes.signIn);
    expect(redirect(AuthStatus.signedOut, Routes.splash), Routes.signIn);
    expect(redirect(AuthStatus.signedOut, Routes.signIn), isNull);
    expect(redirect(AuthStatus.signedOut, Routes.enterCode), isNull);
    expect(redirect(AuthStatus.signedOut, Routes.help), isNull);
  });

  test('new users must set up their profile first (FR-38)', () {
    expect(redirect(AuthStatus.needsProfile, Routes.home), Routes.completeProfile);
    expect(redirect(AuthStatus.needsProfile, Routes.signIn), Routes.completeProfile);
    expect(redirect(AuthStatus.needsProfile, Routes.completeProfile), isNull);
  });

  test('signed-in users skip the sign-in screens', () {
    expect(redirect(AuthStatus.signedIn, Routes.signIn), Routes.home);
    expect(redirect(AuthStatus.signedIn, Routes.completeProfile), Routes.home);
    expect(redirect(AuthStatus.signedIn, Routes.splash), Routes.home);
    expect(redirect(AuthStatus.signedIn, Routes.profile), isNull);
    expect(redirect(AuthStatus.signedIn, Routes.help), isNull);
  });

  test('a sign-in link from the email opens the finish screen with the link', () {
    const link = '/__/auth/links?mode=signIn&oobCode=abc';
    final target = redirect(AuthStatus.signedOut, link, isLink: true);

    final uri = Uri.parse(target!);
    expect(uri.path, Routes.finishSignIn);
    expect(uri.queryParameters['link'], link);
    expect(redirect(AuthStatus.signedOut, target, isLink: true), isNull, reason: 'no redirect loop');
  });
}
