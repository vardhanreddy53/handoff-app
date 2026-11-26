import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';

void main() {
  late MockAuthService service;
  late StreamController<User?> users;
  late AuthController controller;

  setUp(() {
    service = MockAuthService();
    users = StreamController<User?>();
    when(service.authChanges()).thenAnswer((_) => users.stream);
    controller = AuthController(service, clock: () => testNow);
  });

  tearDown(() async {
    controller.dispose();
    await users.close();
  });

  test('status follows the signed-in user', () async {
    expect(controller.status, AuthStatus.unknown);

    users.add(null);
    await pumpEventQueue();
    expect(controller.status, AuthStatus.signedOut);

    users.add(testUser(profileComplete: false));
    await pumpEventQueue();
    expect(controller.status, AuthStatus.needsProfile);

    users.add(testUser());
    await pumpEventQueue();
    expect(controller.status, AuthStatus.signedIn);
    expect(controller.user?.name, 'Arjun R.');
  });

  test('a broken session stream signs the user out with a message', () async {
    users.addError(Exception('boom'));
    await pumpEventQueue();
    expect(controller.status, AuthStatus.signedOut);
    expect(controller.error, isNotNull);
  });

  test('sendLink remembers where and when the email went', () async {
    final ok = await controller.sendLink(' Arjun.R@northeastern.edu');

    expect(ok, isTrue);
    expect(controller.sentToEmail, 'arjun.r@northeastern.edu');
    expect(controller.sentAt, testNow);
    expect(controller.busy, isFalse);
  });

  test('sendLink shows the error and returns false on failure', () async {
    when(service.sendSignInLink(any)).thenThrow(const AppException('No connection.', kind: AppErrorKind.network));

    final ok = await controller.sendLink('arjun.r@northeastern.edu');

    expect(ok, isFalse);
    expect(controller.error?.message, 'No connection.');
    expect(controller.sentToEmail, isNull);
  });

  test('verifyCode uses the email the code was sent to', () async {
    when(service.completeWithCode(any, any)).thenAnswer((_) async => testUser());
    await controller.sendLink('arjun.r@northeastern.edu');

    final ok = await controller.verifyCode('482173');

    expect(ok, isTrue);
    verify(service.completeWithCode('arjun.r@northeastern.edu', '482173'));
  });

  test('verifyCode without an email asks for the email first', () async {
    final ok = await controller.verifyCode('482173');
    expect(ok, isFalse);
    expect(controller.error?.message, 'Enter your email first.');
    verifyNever(service.completeWithCode(any, any));
  });

  test('ignores a second tap while busy', () async {
    final pending = Completer<void>();
    when(service.sendSignInLink(any)).thenAnswer((_) => pending.future);

    final first = controller.sendLink('arjun.r@northeastern.edu');
    final second = await controller.sendLink('arjun.r@northeastern.edu');
    pending.complete();

    expect(second, isFalse);
    expect(await first, isTrue);
    verify(service.sendSignInLink(any)).called(1);
  });

  test('unexpected errors become a plain message', () async {
    when(service.signOut()).thenThrow(StateError('internal'));
    await controller.signOut();
    expect(controller.error?.message, AppException.generic.message);
  });
}
