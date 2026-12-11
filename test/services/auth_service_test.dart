import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/data/repositories/auth_gateway.dart';
import 'package:handoff/services/auth_service.dart';
import 'package:mockito/mockito.dart';

import '../helpers.dart';
import '../mocks.dart';

void main() {
  late MockAuthGateway gateway;
  late MockUserRepository users;
  late AuthService service;
  const account = AuthAccount(uid: 'u1', email: 'Arjun.R@northeastern.edu');

  setUp(() {
    gateway = MockAuthGateway();
    users = MockUserRepository();
    service = AuthService(
      gateway: gateway,
      users: users,
      clock: () => testNow,
      localTimeZone: () async => 'Asia/Kolkata',
    );
  });

  group('sendSignInLink', () {
    test('normalizes the email, remembers it, and asks for the email', () async {
      await service.sendSignInLink('  Arjun.R@Northeastern.edu ');

      verifyInOrder([
        gateway.savePendingEmail('arjun.r@northeastern.edu'),
        gateway.requestSignInEmail('arjun.r@northeastern.edu'),
      ]);
    });

    test('rejects a non-Northeastern email before sending anything', () async {
      await expectLater(
        service.sendSignInLink('arjun@gmail.com'),
        throwsA(isA<AppException>().having((e) => e.kind, 'kind', AppErrorKind.validation)),
      );
      verifyNever(gateway.requestSignInEmail(any));
    });
  });

  group('completeWithLink', () {
    test('signs in with the remembered email and creates the user the first time', () async {
      when(gateway.readPendingEmail()).thenAnswer((_) async => 'arjun.r@northeastern.edu');
      when(gateway.signInWithLink(email: anyNamed('email'), link: anyNamed('link'))).thenAnswer((_) async => account);
      when(users.getById('u1')).thenAnswer((_) async => null);

      final user = await service.completeWithLink('https://link');

      verify(gateway.signInWithLink(email: 'arjun.r@northeastern.edu', link: 'https://link'));
      verify(gateway.clearPendingEmail());
      final created = verify(users.create(captureAny)).captured.single as User;
      expect(created.id, 'u1');
      expect(created.email, 'arjun.r@northeastern.edu');
      expect(created.emailVerified, isTrue);
      expect(created.profileComplete, isFalse);
      expect(created.createdAt, testNow);
      expect(user.id, 'u1');
    });

    test('returns the existing user without creating a new one', () async {
      when(gateway.readPendingEmail()).thenAnswer((_) async => 'arjun.r@northeastern.edu');
      when(gateway.signInWithLink(email: anyNamed('email'), link: anyNamed('link'))).thenAnswer((_) async => account);
      when(users.getById('u1')).thenAnswer((_) async => testUser());

      final user = await service.completeWithLink('https://link');

      expect(user.name, 'Arjun R.');
      verifyNever(users.create(any));
    });

    test('explains what to do when the link is opened on another phone', () async {
      when(gateway.readPendingEmail()).thenAnswer((_) async => null);

      await expectLater(
        service.completeWithLink('https://link'),
        throwsA(isA<AppException>().having((e) => e.message, 'message', contains('6-digit code'))),
      );
      verifyNever(gateway.signInWithLink(email: anyNamed('email'), link: anyNamed('link')));
    });
  });

  group('completeWithCode', () {
    test('verifies the code and signs in', () async {
      when(gateway.signInWithCode(email: anyNamed('email'), code: anyNamed('code'))).thenAnswer((_) async => account);
      when(users.getById('u1')).thenAnswer((_) async => testUser());

      await service.completeWithCode('Arjun.R@northeastern.edu', ' 482173 ');

      verify(gateway.signInWithCode(email: 'arjun.r@northeastern.edu', code: '482173'));
      verify(gateway.clearPendingEmail());
    });

    test('rejects a code that is not 6 digits without calling the backend', () async {
      await expectLater(service.completeWithCode('arjun.r@northeastern.edu', '4821'), throwsA(isA<AppException>()));
      verifyNever(gateway.signInWithCode(email: anyNamed('email'), code: anyNamed('code')));
    });

    test('passes backend errors through', () async {
      when(gateway.signInWithCode(email: anyNamed('email'), code: anyNamed('code')))
          .thenThrow(const AppException("That code doesn't match.", kind: AppErrorKind.validation));

      await expectLater(
        service.completeWithCode('arjun.r@northeastern.edu', '000000'),
        throwsA(isA<AppException>().having((e) => e.message, 'message', "That code doesn't match.")),
      );
    });
  });

  group('authChanges', () {
    test('emits the user profile while signed in and null after signing out', () async {
      final accounts = StreamController<AuthAccount?>();
      final userDoc = StreamController<User?>();
      when(gateway.accountChanges()).thenAnswer((_) => accounts.stream);
      when(users.getById('u1')).thenAnswer((_) async => testUser());
      when(users.watchById('u1')).thenAnswer((_) => userDoc.stream);

      final emitted = <String?>[];
      final sub = service.authChanges().listen((u) => emitted.add(u?.name));

      accounts.add(account);
      await pumpEventQueue();
      userDoc.add(testUser(name: 'Arjun R.'));
      await pumpEventQueue();
      accounts.add(null);
      await pumpEventQueue();

      expect(emitted, ['Arjun R.', null]);
      expect(userDoc.hasListener, isFalse, reason: 'stops watching the old user after sign-out');

      await sub.cancel();
      await accounts.close();
      await userDoc.close();
    });

    test('signing in with a code creates the user once, though authChanges sees the sign-in too', () async {
      final signedIn = StreamController<AuthAccount?>();
      when(gateway.accountChanges()).thenAnswer((_) => signedIn.stream);
      when(gateway.signInWithCode(email: anyNamed('email'), code: anyNamed('code'))).thenAnswer((_) async {
        signedIn.add(account); // Firebase reports the sign-in while it completes.
        return account;
      });
      final created = Completer<String>();
      when(users.getById('u1')).thenAnswer((_) async => null);
      when(users.create(any)).thenAnswer((_) => created.future);
      when(users.watchById('u1')).thenAnswer((_) => const Stream.empty());

      final sub = service.authChanges().listen((_) {});
      final done = service.completeWithCode('arjun.r@northeastern.edu', '482173');
      await pumpEventQueue();
      created.complete('u1');
      await done;
      await pumpEventQueue();

      verify(users.create(any)).called(1);
      await sub.cancel();
      await signedIn.close();
    });

    test('creates the user document for a new account', () async {
      when(gateway.accountChanges()).thenAnswer((_) => Stream.value(account));
      when(users.getById('u1')).thenAnswer((_) async => null);
      when(users.watchById('u1')).thenAnswer((_) => const Stream.empty());

      final sub = service.authChanges().listen((_) {});
      await pumpEventQueue();

      verify(users.create(any)).called(1);
      await sub.cancel();
    });
  });

  group('time zone (NFR-8)', () {
    setUp(() {
      when(gateway.signInWithCode(email: anyNamed('email'), code: anyNamed('code'))).thenAnswer((_) async => account);
    });

    test('a new user gets the phone time zone as an IANA name', () async {
      when(users.getById('u1')).thenAnswer((_) async => null);

      await service.completeWithCode('arjun.r@northeastern.edu', '482173');

      final created = verify(users.create(captureAny)).captured.single as User;
      expect(created.timeZone, 'Asia/Kolkata');
    });

    test('an existing user is updated when the phone is in a new time zone', () async {
      when(users.getById('u1')).thenAnswer((_) async => testUser()..timeZone = 'EST');

      final user = await service.completeWithCode('arjun.r@northeastern.edu', '482173');

      expect(user.timeZone, 'Asia/Kolkata');
      final saved = verify(users.update(captureAny)).captured.single as User;
      expect(saved.timeZone, 'Asia/Kolkata');
    });

    test('no write when the time zone is unchanged or unknown', () async {
      when(users.getById('u1')).thenAnswer((_) async => testUser()..timeZone = 'Asia/Kolkata');
      await service.completeWithCode('arjun.r@northeastern.edu', '482173');

      final unknown = AuthService(gateway: gateway, users: users, localTimeZone: () async => '');
      await unknown.completeWithCode('arjun.r@northeastern.edu', '482173');

      verifyNever(users.update(any));
    });
  });

  test('deleteAccount and signOut go to the gateway', () async {
    await service.signOut();
    await service.deleteAccount();
    verify(gateway.signOut());
    verify(gateway.deleteAccount());
  });
}
