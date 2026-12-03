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
  late MockHandoffService handoffService;
  late StreamController<List<Handoff>> stream;

  setUp(() {
    addresses = MockAddressService();
    handoffService = MockHandoffService();
    stream = StreamController<List<Handoff>>.broadcast();
    when(addresses.watchHandoffs('u1')).thenAnswer((_) => stream.stream);
  });

  tearDown(() => stream.close());

  group('HomeController', () {
    test('loads, then shows the handoffs as they change', () async {
      final home = HomeController(addresses, handoffService: handoffService, userId: 'u1');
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
      final home = HomeController(addresses, handoffService: handoffService, userId: 'u1');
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

    test('knows which roles are taken, so their start buttons are off', () async {
      final home = HomeController(addresses, handoffService: handoffService, userId: 'u1');
      stream.add([handoff(id: 'in', moveDate: now)]);
      await pumpEventQueue();

      expect(home.activeFor(HandoffRole.movingIn)?.id, 'in');
      expect(home.activeFor(HandoffRole.movingOut), isNull);
      home.dispose();
    });

    test('delete passes on the reason it was refused', () async {
      final home = HomeController(addresses, handoffService: handoffService, userId: 'u1');
      final move = handoff(moveDate: now);
      when(handoffService.delete(move, userId: 'u1')).thenThrow(
        const AppException('You have a deal for this move. Finish or cancel it first.', kind: AppErrorKind.validation),
      );

      expect(await home.delete(move), 'You have a deal for this move. Finish or cancel it first.');
      expect(home.deletingId, isNull);
      home.dispose();
    });

    test('ignores updates after it is disposed', () async {
      final home = HomeController(addresses, handoffService: handoffService, userId: 'u1')..dispose();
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
            create: (_) => HomeController(addresses, handoffService: handoffService, userId: 'u1'),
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

    testWidgets('a role you already have can\'t be started again', (tester) async {
      await pump(tester);
      stream.add([handoff(id: 'out', role: HandoffRole.movingOut, moveDate: TimeFormatter.bostonToUtc(2026, 9, 20, 12))]);
      await tester.pump();

      expect(find.text('You already have one. Delete it above to add another.'), findsOneWidget);
      expect(find.text('See items at your address'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp("^I'm moving out"))),
        isSemantics(isButton: true, isEnabled: false, hasEnabledState: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel(RegExp("^I'm moving in"))),
        isSemantics(isButton: true, isEnabled: true, hasEnabledState: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('Delete asks first, then deletes the move', (tester) async {
      final move = handoff(id: 'in', moveDate: TimeFormatter.bostonToUtc(2026, 9, 1, 12));
      when(handoffService.delete(any, userId: anyNamed('userId'))).thenAnswer((_) async {});
      await tester.pumpWidget(const SizedBox());
      await pumpWithScaffold(tester, users, auth, addresses, handoffService);
      stream.add([move]);
      await tester.pump();

      await tester.tap(find.byTooltip('Delete this move'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this move?'), findsOneWidget);
      expect(find.textContaining('Your open requests for 242 Mission Hill Ave, Unit 2 are withdrawn'), findsOneWidget);

      await tester.tap(find.text('Keep it'));
      await tester.pumpAndSettle();
      verifyNever(handoffService.delete(any, userId: anyNamed('userId')));

      await tester.tap(find.byTooltip('Delete this move'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      verify(handoffService.delete(move, userId: 'u1'));
      expect(find.text('Move deleted.'), findsOneWidget);
    });

    testWidgets('a refused delete says why', (tester) async {
      final move = handoff(id: 'out', role: HandoffRole.movingOut, moveDate: TimeFormatter.bostonToUtc(2026, 9, 20, 12));
      when(handoffService.delete(any, userId: anyNamed('userId'))).thenThrow(const AppException(
        'An item from this move is in a deal. Finish or cancel the deal first.',
        kind: AppErrorKind.validation,
      ));
      await pumpWithScaffold(tester, users, auth, addresses, handoffService);
      stream.add([move]);
      await tester.pump();

      await tester.tap(find.byTooltip('Delete this move'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Your unsold items at 242 Mission Hill Ave, Unit 2 come off Browse'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(find.text('An item from this move is in a deal. Finish or cancel the deal first.'), findsOneWidget);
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

/// Home inside a Scaffold host, so snackbars from the Delete flow have somewhere to show.
Future<void> pumpWithScaffold(
  WidgetTester tester,
  StreamController<User?> users,
  AuthController auth,
  MockAddressService addresses,
  MockHandoffService handoffService,
) async {
  users.add(testUser()..timeZone = 'America/New_York');
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => ChangeNotifierProvider(
        create: (_) => HomeController(addresses, handoffService: handoffService, userId: 'u1'),
        child: HomeScreen(now: () => now),
      ),
    ),
  ]);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        Provider<ChatService>.value(value: MockChatService()),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pump();
}
