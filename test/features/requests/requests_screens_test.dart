import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/core/widgets/initials_avatar.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/data/models/request_sort.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/requests/controllers/buyer_request_controller.dart';
import 'package:handoff/features/requests/controllers/offer_accepted_controller.dart';
import 'package:handoff/features/requests/controllers/requests_controller.dart';
import 'package:handoff/features/requests/screens/offer_accepted_screen.dart';
import 'package:handoff/features/requests/screens/requests_screen.dart';
import 'package:handoff/features/requests/widgets/my_request_panel.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import '../../accessibility.dart';

/// Shows [screen] with [controller] and a signed-in user, at phone size.
Future<void> pumpWith<T extends ChangeNotifier>(
  WidgetTester tester,
  T controller,
  Widget screen, {
  bool dark = false,
  double scale = 1,
  ChatService? chats,
}) async {
  tester.view.physicalSize = const Size(360 * 3, 690 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final authService = MockAuthService();
  final users = StreamController<User?>();
  when(authService.authChanges()).thenAnswer((_) => users.stream);
  final auth = AuthController(authService, clock: () => testNow);
  addTearDown(auth.dispose);
  addTearDown(() => unawaited(users.close()));
  users.add(testUser(id: 'u1', name: 'Maya C.')..timeZone = 'Asia/Kolkata');
  await tester.pump();

  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, _) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider<T>.value(value: controller),
          Provider<ChatService>.value(value: chats ?? MockChatService()),
        ],
        child: screen,
      ),
    ),
    GoRoute(path: '/chat/:id', builder: (_, state) => Text('Chat ${state.pathParameters['id']}')),
    GoRoute(path: '/my-items', builder: (_, state) => Text('My items ${state.uri.queryParameters['tab']}')),
    GoRoute(path: '/my-items/deal/:id', builder: (_, state) => Text('Deal ${state.pathParameters['id']}')),
    GoRoute(path: '/my-items/deal/:id/advance', builder: (_, state) => Text('Send advance ${state.pathParameters['id']}')),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    routerConfig: router,
  ));
  await tester.pumpAndSettle();
}

Finder moneyField() => find.byWidgetPredicate((w) => w is TextField && w.decoration?.prefixText == r'$ ');

void main() {
  late MockRequestService requests;
  late MockDealService deals;
  late MockListingService listings;
  late MockProfileService profile;

  setUp(() {
    requests = MockRequestService();
    deals = MockDealService();
    listings = MockListingService();
    profile = MockProfileService();
    when(deals.now()).thenReturn(testNow.add(const Duration(hours: 1)));
  });

  group('Requests (wireframe 07)', () {
    final pending = [
      testRequest(id: 'r1', type: RequestType.buy, message: 'Is it sturdy?'),
      testRequest(
        id: 'r2',
        buyerId: 'u3',
        buyerName: 'Priya S.',
        type: RequestType.offer,
        amountCents: 3500,
        unitLabel: 'Unit 3',
        sameUnit: false,
      ),
    ];

    RequestsController seller({Item? item, List<Request>? list, Deal? deal}) {
      when(listings.watchItem('i1')).thenAnswer((_) => Stream.value(item ?? testItem(published: true)));
      when(requests.watchForItem('i1', sellerId: 'u1')).thenAnswer((_) => Stream.value(list ?? pending));
      when(deals.watchDeal('deal1')).thenAnswer((_) => Stream.value(deal));
      final c = RequestsController(requests, deals, listings, profile,
          itemId: 'i1', sellerId: 'u1', sellerName: 'Maya C.');
      addTearDown(c.dispose);
      return c;
    }

    RequestsController withDeal() => seller(
          item: testItem(published: true)..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'deal1', now: testNow),
          list: [
            testRequest(status: RequestStatus.accepted, dealId: 'deal1'),
            testRequest(id: 'r2', buyerName: 'Priya S.', status: RequestStatus.queued, queuePosition: 1),
          ],
          deal: testDeal(advanceCents: 1000, queued: ['r2']),
        );

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders requests and a deal, meeting accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await pumpWith(tester, seller(), const RequestsScreen(), dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
          expect(find.text('Requests'), findsOneWidget);
          if (scale == 1) expect(find.text('Your unit'), findsOneWidget, reason: 'Arjun moves into the seller unit');

          await pumpWith(tester, withDeal(), const RequestsScreen(), dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets('Message opens the chat with that buyer (FR-36)', (tester) async {
      final chats = MockChatService();
      when(chats.startAsSeller(
        request: anyNamed('request'),
        sellerMoveOut: anyNamed('sellerMoveOut'),
        sellerId: 'u1',
        sellerName: 'Maya C.',
      )).thenAnswer((_) async => 'i1_u2');
      await pumpWith(tester, seller(), const RequestsScreen(), chats: chats);

      await tester.tap(find.byTooltip('Message Arjun'));
      await tester.pumpAndSettle();

      final request = verify(chats.startAsSeller(
        request: captureAnyNamed('request'),
        sellerMoveOut: anyNamed('sellerMoveOut'),
        sellerId: 'u1',
        sellerName: 'Maya C.',
      )).captured.single as Request;
      expect(request.id, 'r1');
      expect(find.text('Chat i1_u2'), findsOneWidget);
    });

    testWidgets('shows name, unit, amount, and message, highest offer first (FR-16, FR-17)', (tester) async {
      await pumpWith(tester, seller(), const RequestsScreen());

      expect(find.text('Moving into Unit 2, Sep 1'), findsOneWidget);
      expect(find.text('Buy at price'), findsOneWidget);
      expect(find.text('"Is it sturdy?"'), findsOneWidget);
      expect(find.textContaining('Requests stay open until Aug 31'), findsOneWidget);
      expect(find.text('Highest offer'), findsOneWidget);
      expect(find.text(r'Listed at $40. 2 requests'), findsOneWidget);
      final first = tester.widget<InitialsAvatar>(find.byType(InitialsAvatar).first);
      expect(first.name, 'Arjun R.', reason: r'$40 comes before $35');
    });

    testWidgets('accept asks for the advance and explains what happens (FR-18, FR-21)', (tester) async {
      when(requests.accept(any,
              sellerId: anyNamed('sellerId'), sellerName: anyNamed('sellerName'), advanceCents: anyNamed('advanceCents')))
          .thenAnswer((_) async => testDeal(advanceCents: 1000));
      await pumpWith(tester, seller(), const RequestsScreen());

      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Accept').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Accept').first);
      await tester.pumpAndSettle();
      expect(find.text("Accept Arjun's request"), findsOneWidget);
      expect(find.text('The item is hidden from everyone else.'), findsOneWidget);

      await tester.enterText(moneyField(), '50');
      await tester.pump();
      expect(find.textContaining(r'Enter an amount from $0 to $40'), findsOneWidget);
      await tester.enterText(moneyField(), '10');
      await tester.pump();
      await tester.tap(find.text(r'Accept and ask for $10'));
      await tester.pumpAndSettle();

      verify(requests.accept(any, sellerId: 'u1', sellerName: 'Maya C.', advanceCents: 1000)).called(1);
      expect(find.text('Request accepted.'), findsOneWidget);
    });

    testWidgets('counter sends a new price with a message (FR-16)', (tester) async {
      await pumpWith(tester, seller(), const RequestsScreen());

      await tester.scrollUntilVisible(find.text('Priya S.'), 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Counter').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Counter').last);
      await tester.pumpAndSettle();
      await tester.enterText(moneyField(), '38');
      await tester.enterText(find.widgetWithText(TextField, 'Add a message for Priya (optional)'), 'Final price');
      await tester.pump();
      await tester.tap(find.text(r'Counter with $38'));
      await tester.pumpAndSettle();

      verify(requests.counter(any, sellerId: 'u1', amountCents: 3800, message: 'Final price')).called(1);
    });

    testWidgets('a countered request waits for the buyer', (tester) async {
      await pumpWith(
        tester,
        seller(list: [testRequest()..counter(4500, null, testNow)]),
        const RequestsScreen(),
      );
      expect(find.text('Your counter'), findsOneWidget);
      expect(find.text('Waiting for Arjun to answer your counter.'), findsOneWidget);
      expect(find.text('Accept'), findsNothing);
    });

    testWidgets('the sort sheet changes the order and can remember it (FR-17)', (tester) async {
      await pumpWith(tester, seller(), const RequestsScreen());

      await tester.tap(find.text('Highest offer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remember my choice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(find.text('Unit, low to high'), findsOneWidget);
      verify(profile.saveRequestSort('u1', const RequestSort(RequestSortField.unit, SortOrder.ascending))).called(1);
    });

    testWidgets('an accepted deal shows the deadline and next in line; the seller can cancel (FR-19, FR-42)',
        (tester) async {
      await pumpWith(tester, withDeal(), const RequestsScreen());

      expect(find.text('You accepted Arjun R.'), findsOneWidget);
      expect(find.text(r'Advance $10. Balance at move-in $30.'), findsOneWidget);
      expect(find.textContaining('Waiting for Arjun to confirm by Aug 21, 10:00 AM Boston'), findsOneWidget);
      expect(find.text('NEXT IN LINE (1)'), findsOneWidget);
      expect(find.text('Priya S.'), findsOneWidget);

      await tester.tap(find.text('Cancel deal'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel this deal?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Changed plans');
      await tester.tap(find.widgetWithText(TextButton, 'Cancel deal').last);
      await tester.pumpAndSettle();

      verify(deals.cancel(any, userId: 'u1', reason: 'Changed plans')).called(1);
    });

    testWidgets('no requests yet', (tester) async {
      await pumpWith(tester, seller(list: const []), const RequestsScreen());
      expect(find.textContaining('No requests yet.'), findsOneWidget);
    });
  });

  group('Offer accepted (FR-20)', () {
    OfferAcceptedController buyerDeal(Deal deal) {
      when(deals.watchDeal('deal1')).thenAnswer((_) => Stream.value(deal));
      final c = OfferAcceptedController(deals, dealId: 'deal1', userId: 'u2');
      addTearDown(c.dispose);
      return c;
    }

    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('renders and meets accessibility guidelines (${dark ? 'dark' : 'light'}, ${scale}x text)', (tester) async {
          await pumpWith(tester, buyerDeal(testDeal(advanceCents: 1000)), const OfferAcceptedScreen(),
              dark: dark, scale: scale);
          expect(tester.takeException(), isNull);
          await expectMeetsAccessibilityGuidelines(tester);
        });
      }
    }

    testWidgets(r'a $0 advance: confirm makes it yours', (tester) async {
      await pumpWith(tester, buyerDeal(testDeal()), const OfferAcceptedScreen());

      expect(find.text(r'Maya accepted your $40 request'), findsOneWidget);
      expect(find.text('No advance needed. Confirm and the item is yours.'), findsOneWidget);
      expect(find.textContaining('Confirm by Aug 21, 10:00 AM Boston (7:30 PM your time)'), findsOneWidget);
      expect(find.textContaining('23 h'), findsOneWidget);

      await tester.tap(find.text("Confirm, it's mine"));
      await tester.pumpAndSettle();
      verify(deals.confirmZeroAdvance(any, buyerId: 'u2')).called(1);
    });

    testWidgets('with an advance: the balance is shown and Send opens the advance screen (FR-21)', (tester) async {
      await pumpWith(tester, buyerDeal(testDeal(advanceCents: 1000)), const OfferAcceptedScreen());
      expect(find.text(r'$30', skipOffstage: false), findsOneWidget);
      await tester.tap(find.text(r'Send the $10 advance'));
      await tester.pumpAndSettle();
      expect(find.text('Send advance deal1'), findsOneWidget);
    });

    testWidgets("after 'Not received' the buyer is asked to send again", (tester) async {
      final deal = testDeal(advanceCents: 1000, status: DealStatus.advancePending)
        ..advance.markSent(PaymentMethod.venmo, testNow)
        ..advance.markNotReceived(testNow);
      await pumpWith(tester, buyerDeal(deal), const OfferAcceptedScreen());
      expect(find.text("Maya didn't get the advance"), findsOneWidget);
      await tester.tap(find.text('Send it again'));
      await tester.pumpAndSettle();
      expect(find.text('Send advance deal1'), findsOneWidget);
    });

    testWidgets('pass asks first, then goes back to My items', (tester) async {
      await pumpWith(tester, buyerDeal(testDeal()), const OfferAcceptedScreen());

      await tester.tap(find.text('Pass on this item'));
      await tester.pumpAndSettle();
      expect(find.text('Pass on this item?'), findsOneWidget);
      await tester.tap(find.text('Pass'));
      await tester.pumpAndSettle();

      verify(deals.pass(any, buyerId: 'u2')).called(1);
      expect(find.text('My items buying'), findsOneWidget);
    });

    testWidgets('a sold deal can be cancelled (FR-42)', (tester) async {
      await pumpWith(tester, buyerDeal(testDeal(status: DealStatus.sold)), const OfferAcceptedScreen());
      expect(find.text('The item is yours'), findsOneWidget);
      expect(find.text('Pass on this item'), findsNothing);

      await tester.tap(find.text('Cancel deal'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Cancel deal').last);
      await tester.pumpAndSettle();
      verify(deals.cancel(any, userId: 'u2', reason: null)).called(1);
    });

    testWidgets("after the deadline it says time's up", (tester) async {
      when(deals.now()).thenReturn(testNow.add(const Duration(hours: 30)));
      await pumpWith(tester, buyerDeal(testDeal(status: DealStatus.timedOut)), const OfferAcceptedScreen());
      expect(find.text("Time's up"), findsOneWidget);
      expect(find.text('Pass on this item'), findsNothing);
    });
  });

  group('My request panel on the item page (FR-15, FR-16)', () {
    late StreamController<Request?> mine;

    setUp(() {
      mine = StreamController<Request?>.broadcast();
      when(requests.watchMine('i1', 'u1')).thenAnswer((_) => mine.stream);
    });

    tearDown(() => mine.close());

    Future<BuyerRequestController> panel(WidgetTester tester, Request? request, {double scale = 1}) async {
      final c = BuyerRequestController(requests, itemId: 'i1', buyerId: 'u1', buyerName: 'Maya C.');
      addTearDown(c.dispose);
      await pumpWith(
        tester,
        c,
        Scaffold(
          body: const SizedBox.shrink(),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: MyRequestPanel(item: testItem(published: true, sellerId: 'u9'), sellerFirstName: 'Leo'),
            ),
          ),
        ),
        scale: scale,
      );
      mine.add(request);
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('Buy opens the sheet and sends the request', (tester) async {
      when(requests.sendRequest(
        item: anyNamed('item'),
        buyerId: anyNamed('buyerId'),
        buyerName: anyNamed('buyerName'),
        type: anyNamed('type'),
        offerCents: anyNamed('offerCents'),
        message: anyNamed('message'),
      )).thenAnswer((_) async => testRequest(buyerId: 'u1'));
      await panel(tester, null);
      expect(find.text('Leo sees your name and unit, not your phone or email.'), findsOneWidget);

      await tester.tap(find.text(r'Buy for $40'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Your request stays open until the item is sold'), findsOneWidget);
      await tester.tap(find.text('Send request'));
      await tester.pumpAndSettle();

      verify(requests.sendRequest(
        item: anyNamed('item'),
        buyerId: 'u1',
        buyerName: 'Maya C.',
        type: RequestType.buy,
        offerCents: null,
        message: null,
      )).called(1);
      expect(find.text('Request sent.'), findsOneWidget);
    });

    testWidgets('Offer a price sends the amount', (tester) async {
      when(requests.sendRequest(
        item: anyNamed('item'),
        buyerId: anyNamed('buyerId'),
        buyerName: anyNamed('buyerName'),
        type: anyNamed('type'),
        offerCents: anyNamed('offerCents'),
        message: anyNamed('message'),
      )).thenAnswer((_) async => testRequest(buyerId: 'u1', type: RequestType.offer, amountCents: 3250));
      await panel(tester, null);
      await tester.tap(find.text('Offer a price'));
      await tester.pumpAndSettle();
      await tester.enterText(moneyField(), '32.50');
      await tester.pump();
      await tester.tap(find.text(r'Offer $32.50'));
      await tester.pumpAndSettle();
      verify(requests.sendRequest(
        item: anyNamed('item'),
        buyerId: 'u1',
        buyerName: 'Maya C.',
        type: RequestType.offer,
        offerCents: 3250,
        message: null,
      )).called(1);
    });

    testWidgets('a counter can be accepted; withdraw asks first', (tester) async {
      await panel(tester, testRequest(buyerId: 'u1')..counter(3800, 'Lowest I can go', testNow), scale: 2);
      expect(tester.takeException(), isNull);
      await expectMeetsAccessibilityGuidelines(tester);
      expect(find.text(r'Leo countered with $38'), findsOneWidget);
      expect(find.text('Lowest I can go'), findsOneWidget);

      await tester.tap(find.text(r'Accept $38'));
      await tester.pumpAndSettle();
      verify(requests.acceptCounter(any, buyerId: 'u1')).called(1);

      await tester.tap(find.text('Withdraw'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Withdraw').last);
      await tester.pumpAndSettle();
      verify(requests.withdraw(any, buyerId: 'u1')).called(1);
    });

    testWidgets('in line, and accepted with a link to the deal', (tester) async {
      await panel(tester, testRequest(buyerId: 'u1', status: RequestStatus.queued, queuePosition: 1));
      expect(find.text("You're next in line"), findsOneWidget);

      mine.add(testRequest(buyerId: 'u1', status: RequestStatus.accepted, dealId: 'deal1')
        ..confirmBy = DateTime.utc(2026, 8, 21, 14));
      await tester.pumpAndSettle();
      expect(find.text('Leo accepted your request'), findsOneWidget);
      await tester.tap(find.text('Confirm or pass'));
      await tester.pumpAndSettle();
      expect(find.text('Deal deal1'), findsOneWidget);
    });
  });
}
