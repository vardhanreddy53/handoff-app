import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/core/utils/time_formatter.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/home/controllers/home_controller.dart';
import 'package:handoff/features/home/screens/home_screen.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../chat/chat_test_data.dart';
import '../../mocks.dart';

/// Aug 28, noon Boston: 3 days before an Aug 31 move-out.
final DateTime now = TimeFormatter.bostonToUtc(2026, 8, 28, 12);

Handoff handoff({
  String id = 'h1',
  HandoffRole role = HandoffRole.movingIn,
  required DateTime moveDate,
  String address = '242 Mission Hill Ave',
  String unit = 'Unit 2',
}) {
  return Handoff(
    id: id,
    userId: 'u1',
    addressId: 'a1',
    unitId: 'a1_2',
    role: role,
    moveDate: moveDate,
    addressLabel: address,
    unitLabel: unit,
    createdAt: testNow,
  );
}

void main() {
  late MockAddressService addresses;
  late StreamController<List<Handoff>> stream;

  setUp(() {
    addresses = MockAddressService();
    stream = StreamController<List<Handoff>>.broadcast();
    when(addresses.watchHandoffs('u1')).thenAnswer((_) => stream.stream);
  });

  tearDown(() => stream.close());

  group('HomeController', () {
    test('loads, then shows the handoffs as they change', () async {
      final home = HomeController(addresses, userId: 'u1');
      expect(home.loading, isTrue);

      stream.add([handoff(moveDate: now)]);
      await pumpEventQueue();
      expect(home.loading, isFalse);
      expect(home.handoffs, hasLength(1));

      stream.add(const []);
      await pumpEventQueue();
      expect(home.handoffs, isEmpty);
      home.dispose();
    });

    test('shows a plain error and recovers on retry (NFR-10)', () async {
      final home = HomeController(addresses, userId: 'u1');
      stream.addError(Exception('offline'));
      await pumpEventQueue();
      expect(home.error?.kind, AppErrorKind.network);

      home.retry();
      expect(home.loading, isTrue);
      stream.add([handoff(moveDate: now)]);
      await pumpEventQueue();
      expect(home.error, isNull);
      expect(home.handoffs, hasLength(1));
      home.dispose();
    });

    test('ignores updates after it is disposed', () async {
      final home = HomeController(addresses, userId: 'u1')..dispose();
      stream.add([handoff(moveDate: now)]);
      await pumpEventQueue();
      expect(home.handoffs, isEmpty);
    });
  });

  group('HomeScreen', () {
    late AuthController auth;
    late StreamController<User?> users;

    setUp(() {
      final service = MockAuthService();
      users = StreamController<User?>();
      when(service.authChanges()).thenAnswer((_) => users.stream);
      auth = AuthController(service);
    });

    tearDown(() async {
      auth.dispose();
      await users.close();
    });

    Future<void> pump(WidgetTester tester, {String timeZone = 'Asia/Kolkata', ChatService? chats}) async {
      users.add(testUser()..timeZone = timeZone);
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ChangeNotifierProvider(
            create: (_) => HomeController(addresses, userId: 'u1'),
            child: HomeScreen(now: () => now),
          ),
        ),
      ]);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            Provider<ChatService>.value(value: chats ?? MockChatService()),
          ],
          child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
        ),
      );
      await tester.pump();
    }

    testWidgets('the chat icon shows how many chats are unread (FR-36)', (tester) async {
      final chats = MockChatService();
      when(chats.now()).thenReturn(testNow);
      when(chats.watchMine('u1')).thenAnswer((_) => Stream.value([
            testChat(id: 'a', lastSenderId: 'seller'),
            testChat(id: 'b', lastSenderId: 'seller'),
            testChat(id: 'c', lastSenderId: 'u1'),
          ]));
      await pump(tester, chats: chats);
      await tester.pump();

      expect(find.byTooltip('Chats, 2 unread'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('shows the empty state when there are no handoffs', (tester) async {
      await pump(tester);
      stream.add(const []);
      await tester.pump();

      expect(find.text('No handoffs yet'), findsOneWidget);
      expect(find.textContaining("You're not part of a handoff yet"), findsOneWidget);
    });

    testWidgets('shows both roles at once (FR-3), with countdown and expiry warning', (tester) async {
      await pump(tester);
      stream.add([
        handoff(
          id: 'out',
          role: HandoffRole.movingOut,
          moveDate: TimeFormatter.bostonToUtc(2026, 8, 31, 18),
          address: '75 Peterborough St',
          unit: 'Unit 5',
        ),
        handoff(id: 'in', moveDate: TimeFormatter.bostonToUtc(2026, 9, 1, 12)),
      ]);
      await tester.pump();

      expect(find.text('2 handoffs in progress'), findsOneWidget);
      expect(find.text('Moving out, Aug 31'), findsOneWidget);
      expect(find.text('Moving in, Sep 1'), findsOneWidget);
      expect(find.text('75 Peterborough St, Unit 5'), findsOneWidget);
      expect(find.text('242 Mission Hill Ave, Unit 2'), findsOneWidget);
      expect(find.text('In 3 days'), findsOneWidget);
      expect(find.text('In 4 days'), findsOneWidget);
      expect(find.text('Unsold items expire in 3 days'), findsOneWidget);
    });

    testWidgets('move-out time shows Boston and the user\'s own time (NFR-8)', (tester) async {
      await pump(tester);
      stream.add([
        handoff(role: HandoffRole.movingOut, moveDate: TimeFormatter.bostonToUtc(2026, 8, 31, 18)),
      ]);
      await tester.pump();

      // 6:00 PM Boston is 3:30 AM the next day in India.
      expect(find.text('Moves out Aug 31, 6:00 PM Boston (Sep 1, 3:30 AM your time)'), findsOneWidget);
    });

    testWidgets('only Boston time when the user is in Boston', (tester) async {
      await pump(tester, timeZone: 'America/New_York');
      stream.add([
        handoff(role: HandoffRole.movingOut, moveDate: TimeFormatter.bostonToUtc(2026, 8, 31, 18)),
      ]);
      await tester.pump();

      expect(find.text('Moves out Aug 31, 6:00 PM Boston'), findsOneWidget);
    });

    testWidgets('no expiry warning for moving in, or for a move-out far away', (tester) async {
      await pump(tester);
      stream.add([
        handoff(id: 'in', moveDate: TimeFormatter.bostonToUtc(2026, 8, 29, 12)),
        handoff(id: 'out', role: HandoffRole.movingOut, moveDate: TimeFormatter.bostonToUtc(2026, 9, 20, 12)),
      ]);
      await tester.pump();

      expect(find.textContaining('Unsold items expire'), findsNothing);
      expect(find.text('Tomorrow'), findsOneWidget);
    });
  });
}
