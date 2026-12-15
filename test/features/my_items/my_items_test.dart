import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/features/my_items/controllers/my_items_controller.dart';
import 'package:handoff/features/my_items/screens/my_items_screen.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import '../../accessibility.dart';

void main() {
  late MockListingService listings;
  late MockAddressService addresses;
  late MockRequestService requests;
  late MockDealService deals;
  late MockPaymentService payments;
  late StreamController<List<Item>> itemStream;
  late StreamController<List<Handoff>> handoffStream;

  setUp(() {
    listings = MockListingService();
    addresses = MockAddressService();
    requests = MockRequestService();
    deals = MockDealService();
    payments = MockPaymentService();
    itemStream = StreamController<List<Item>>.broadcast();
    handoffStream = StreamController<List<Handoff>>.broadcast();
    when(listings.watchSelling('u1')).thenAnswer((_) => itemStream.stream);
    when(addresses.watchHandoffs('u1')).thenAnswer((_) => handoffStream.stream);
    addTearDown(itemStream.close);
    addTearDown(handoffStream.close);
  });

  /// Seller items in every state: a draft, a listed item, and a sold one.
  List<Item> mixedItems() => [
        testItem(id: 'd1'),
        testItem(id: 'a1', published: true),
        testItem(id: 's1', published: true)..status = ItemStatus.sold,
      ];

  MyItemsController newController({DateTime? now}) {
    final c = MyItemsController(listings, addresses, requests, deals, payments, userId: 'u1', clock: () => now ?? testNow);
    addTearDown(c.dispose);
    return c;
  }

  group('MyItemsController (FR-23)', () {
    test('groups drafts, unsold, and sold items', () async {
      final c = newController();
      expect(c.loading, isTrue);
      itemStream.add(mixedItems());
      handoffStream.add([testHandoff()]);
      await pumpEventQueue();

      expect(c.loading, isFalse);
      expect(c.drafts.map((i) => i.id), ['d1']);
      expect(c.unsold.map((i) => i.id), ['a1']);
      expect(c.sold.map((i) => i.id), ['s1']);
      expect(c.startOnSelling, isTrue);
      expect(c.listableHandoffs, hasLength(1));
    });

    test('warns 3 days before unsold items expire (FR-25)', () async {
      final c = newController(now: DateTime.utc(2026, 8, 29, 14));
      itemStream.add(mixedItems());
      handoffStream.add([testHandoff()]);
      await pumpEventQueue();
      expect(c.expiryWarning, (count: 1, days: 2));

      final early = newController();
      await pumpEventQueue();
      itemStream.add(mixedItems());
      handoffStream.add([testHandoff()]);
      await pumpEventQueue();
      expect(early.expiryWarning, isNull, reason: '11 days away');
    });

    test('someone moving in starts on Buying; after move-out nothing can be listed', () async {
      final c = newController(now: DateTime.utc(2026, 9, 2));
      itemStream.add(const []);
      handoffStream.add([testHandoff(), testHandoff(id: 'h2', role: HandoffRole.movingIn)]);
      await pumpEventQueue();
      expect(c.isBuying, isTrue);
      expect(c.startOnSelling, isFalse);
      expect(c.listableHandoffs, isEmpty);
    });

    test('an error can be retried', () async {
      final c = newController();
      itemStream.addError(Exception('offline'));
      await pumpEventQueue();
      expect(c.error?.canRetry, isTrue);
      c.retry();
      expect(c.error, isNull);
      expect(c.loading, isTrue);
    });
  });

  group('My items screen (wireframe 09)', () {
    Future<void> pump(WidgetTester tester, MyItemsController c, {bool dark = false, double scale = 1}) async {
      tester.view.physicalSize = const Size(360 * 3, 690 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => ChangeNotifierProvider.value(value: c, child: const MyItemsScreen()),
        ),
        GoRoute(path: '/listing', builder: (_, state) => Text('Listing ${state.uri.query}')),
        GoRoute(path: '/my-items/item/:id', builder: (_, state) => Text('Manage ${state.pathParameters['id']}')),
        GoRoute(path: '/handoff/new', builder: (_, state) => Text('New handoff ${state.uri.query}')),
        GoRoute(path: '/my-items/deal/:id', builder: (_, state) => Text('Deal ${state.pathParameters['id']}')),
        GoRoute(path: '/my-items/balance/:id', builder: (_, state) => Text('Balance ${state.pathParameters['id']}')),
        GoRoute(path: '/browse/item/:id', builder: (_, state) => Text('Browse item ${state.pathParameters['id']}')),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        routerConfig: router,
      ));
      await tester.pump();
    }

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('Selling renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          final c = newController(now: DateTime.utc(2026, 8, 30, 14));
          await pump(tester, c, dark: dark, scale: scale);
          itemStream.add(mixedItems());
          handoffStream.add([testHandoff()]);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
          expect(find.text('1 unsold item expires tomorrow.'), findsOneWidget);
          expect(find.text('DRAFTS (1)'), findsOneWidget);
        });
      }
    }

    testWidgets('Add item opens the listing flow for the move out', (tester) async {
      final c = newController();
      await pump(tester, c);
      itemStream.add(mixedItems());
      handoffStream.add([testHandoff()]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add item'));
      await tester.pumpAndSettle();
      expect(find.text('Listing handoff=h1'), findsOneWidget);
    });

    testWidgets('a draft opens the listing flow to finish it', (tester) async {
      final c = newController();
      await pump(tester, c);
      itemStream.add(mixedItems());
      handoffStream.add([testHandoff()]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Draft. Finish it to publish.'));
      await tester.pumpAndSettle();
      expect(find.text('Listing draft=d1'), findsOneWidget);
    });

    testWidgets('a listed item opens its page', (tester) async {
      final c = newController();
      await pump(tester, c);
      itemStream.add(mixedItems());
      handoffStream.add([testHandoff()]);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Listed. No requests yet. Expires Aug 31'));
      await tester.pumpAndSettle();
      expect(find.text('Manage a1'), findsOneWidget);
    });

    testWidgets('Selling shows request counts, the accepted buyer, and who is next in line (FR-19, FR-23)',
        (tester) async {
      when(requests.watchForSeller('u1')).thenAnswer((_) => Stream.value([
            testRequest(id: 'r1', status: RequestStatus.accepted, dealId: 'deal1'),
            testRequest(id: 'r2', buyerName: 'Priya S.', status: RequestStatus.queued, queuePosition: 1),
            testRequest(id: 'r5'),
          ]));
      final accepted = testItem(id: 'i1', published: true)
        ..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'deal1', now: testNow);
      final c = newController();
      await pump(tester, c);
      itemStream.add([accepted]);
      handoffStream.add([testHandoff()]);
      await tester.pumpAndSettle();

      expect(find.text('Waiting for Arjun R. to confirm. Next in line: Priya S.'), findsOneWidget);
      expect(c.requestCount(accepted), 3);
    });

    testWidgets('Buying lists your requests; an accepted one opens the deal (FR-20)', (tester) async {
      when(requests.watchActiveForBuyer('u1')).thenAnswer((_) => Stream.value([
            testRequest(id: 'mine', buyerId: 'u1', status: RequestStatus.accepted, dealId: 'deal1')
              ..confirmBy = DateTime.utc(2026, 8, 21, 14),
            testRequest(id: 'waiting', buyerId: 'u1', type: RequestType.offer, amountCents: 3000),
          ]));
      final c = newController();
      await pump(tester, c);
      itemStream.add(const []);
      handoffStream.add([testHandoff(role: HandoffRole.movingIn)]);
      await tester.pumpAndSettle();

      expect(find.text('YOUR REQUESTS (2)'), findsOneWidget);
      expect(find.text('Waiting for the seller'), findsOneWidget);
      await tester.tap(find.text('Accepted. Confirm by Aug 21, 10:00 AM Boston.'));
      await tester.pumpAndSettle();
      expect(find.text('Deal deal1'), findsOneWidget);
    });

    testWidgets('Buying groups bought items by seller and unit, with the total due at move-in (FR-23)', (tester) async {
      Deal bought(String id, Map<String, Object?> over) =>
          Deal.fromMap(id, {...testDeal(id: id).toMap(), 'buyerId': 'u1', 'status': 'sold', ...over});
      when(deals.watchBuying('u1')).thenAnswer((_) => Stream.value([
            bought('bed', {'advance': {'requestedCents': 1000, 'status': 'received'}}),
            bought('desk', {'itemTitle': 'Desk', 'agreedPriceCents': 2500, 'status': 'advancePending',
                'advance': {'requestedCents': 0, 'status': 'notNeeded'}}),
            bought('lamp', {'itemTitle': 'Desk lamp', 'agreedPriceCents': 0, 'sellerId': 'u7', 'sellerName': 'Leo M.',
                'isSameUnit': false, 'sellerUnitLabel': 'Unit 1'}),
            bought('gone', {'status': 'passed'}),
          ]));
      final c = newController();
      await pump(tester, c);
      itemStream.add(const []);
      handoffStream.add([testHandoff(role: HandoffRole.movingIn, moveDate: DateTime.utc(2026, 9, 1, 16))]);
      await tester.pumpAndSettle();

      expect(c.bought, hasLength(3), reason: 'a passed deal is not bought');
      expect(c.totalDueCents, 5500);
      expect(find.text(r'$55'), findsOneWidget);
      expect(find.text('3 items, 2 sellers'), findsOneWidget);
      expect(find.text('Due at move-in, Sep 1'), findsOneWidget);
      expect(find.text('FROM MAYA C., YOUR UNIT'), findsOneWidget);
      expect(find.text(r'$40. Advance $10, due $30'), findsOneWidget);
      expect(find.text('Advance sent'), findsOneWidget);
      expect(find.text('Start move-in check'), findsOneWidget);
      expect(c.moveInHandoffId, 'h-u2');
      await tester.scrollUntilVisible(find.text('Desk lamp'), 100, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Desk lamp'));
      await tester.pumpAndSettle();
      expect(find.text('FROM LEO M., UNIT 1'), findsOneWidget);

      await tester.tap(find.text('Desk lamp'));
      await tester.pumpAndSettle();
      expect(find.text('Deal lamp'), findsOneWidget);
    });

    testWidgets('Selling: a checked item shows what the buyer owes, then opens the confirm page (FR-28)', (tester) async {
      BalancePayment owed(String status) => BalancePayment.fromMap({
            'buyerId': 'u2', 'sellerId': 'u1', 'buyerHandoffId': 'h-u2', 'buyerName': 'Arjun R.', 'amountCents': 3000,
            'status': status, 'lines': [{'dealId': 'deal1', 'itemId': 's1', 'itemTitle': 'Bed frame'}],
          });
      final payments$ = StreamController<List<BalancePayment>>.broadcast();
      addTearDown(payments$.close);
      when(payments.watchForSeller('u1')).thenAnswer((_) => payments$.stream);
      final checked = testItem(id: 's1', published: true)
        ..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'deal1', now: testNow)
        ..markChecked(testNow);
      final c = newController();
      await pump(tester, c);
      itemStream.add([checked]);
      handoffStream.add([testHandoff()]);
      payments$.add([owed('due')]);
      await tester.pumpAndSettle();
      expect(find.text(r'Checked at move-in. Arjun R. owes you $30.'), findsOneWidget);

      payments$.add([owed('markedPaid')]);
      await tester.pumpAndSettle();
      await tester.tap(find.text(r'Arjun R. paid $30. Tap to confirm.'));
      await tester.pumpAndSettle();
      expect(find.text('Balance h-u2_u1'), findsOneWidget);
    });

    testWidgets('someone not moving out is asked to add their address', (tester) async {
      final c = newController();
      await pump(tester, c);
      itemStream.add(const []);
      handoffStream.add([testHandoff(role: HandoffRole.movingIn)]);
      await tester.pumpAndSettle();

      expect(find.text('Nothing bought yet'), findsOneWidget, reason: 'starts on Buying');
      await tester.tap(find.text('Selling'));
      await tester.pumpAndSettle();
      expect(find.text("You're not moving out yet"), findsOneWidget);
      await tester.tap(find.text("I'm moving out"));
      await tester.pumpAndSettle();
      expect(find.text('New handoff role=moving-out'), findsOneWidget);
    });
  });
}
