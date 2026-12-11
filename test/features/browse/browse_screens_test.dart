import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/core/theme/app_theme.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/photo_request.dart';
import 'package:handoff/data/models/report.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/data/models/user.dart';
import 'package:handoff/features/auth/controllers/auth_controller.dart';
import 'package:handoff/features/browse/controllers/browse_controller.dart';
import 'package:handoff/features/browse/controllers/item_detail_controller.dart';
import 'package:handoff/features/browse/screens/browse_screen.dart';
import 'package:handoff/features/browse/screens/item_detail_screen.dart';
import 'package:handoff/features/requests/controllers/buyer_request_controller.dart';
import 'package:handoff/services/chat_service.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';

import '../../helpers.dart';
import '../../mocks.dart';
import 'browse_test_data.dart';

/// A phone-sized screen, so the 4:3 photo doesn't fill the whole test window.
void phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  late MockBrowseService browse;
  late MockProfileService profiles;
  late MockListingService listing;
  late MockReportService reports;
  late MockAuthService authService;
  late StreamController<User?> users;
  late AuthController auth;

  setUp(() {
    browse = MockBrowseService();
    profiles = MockProfileService();
    listing = MockListingService();
    reports = MockReportService();
    authService = MockAuthService();
    users = StreamController<User?>();
    when(authService.authChanges()).thenAnswer((_) => users.stream);
    auth = AuthController(authService);
    users.add(testUser(id: buyerId)..timeZone = 'America/New_York');
    when(browse.now()).thenReturn(DateTime.utc(2026, 8, 25));
    when(profiles.saveBrowseSort(any, any)).thenAnswer((_) async => testUser());
  });

  tearDown(() async {
    auth.dispose();
    await users.close();
  });

  Future<void> pumpBrowse(WidgetTester tester, {List<Handoff>? handoffs, List<Item>? items}) async {
    when(browse.watchMovingIn(buyerId)).thenAnswer((_) => Stream.value(handoffs ?? [buyerHandoff()]));
    when(browse.watchAvailable(any)).thenAnswer((_) => Stream.value(items ??
        [
          listed('bed', title: 'Bed frame', priceCents: 4000),
          listed('lamp', title: 'Desk lamp', free: true, unitId: 'addr_1', unitLabel: 'Unit 1'),
        ]));
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => ChangeNotifierProvider(
          create: (_) => BrowseController(browse, profiles, userId: buyerId),
          child: const BrowseScreen(),
        ),
        routes: [GoRoute(path: 'browse/item/:id', builder: (_, s) => Text('detail ${s.pathParameters['id']}'))],
      ),
    ]);
    await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
    await tester.pumpAndSettle();
  }

  group('BrowseScreen (wireframe 05)', () {
    testWidgets('shows items with their unit tags, cheapest first', (tester) async {
      await pumpBrowse(tester);

      expect(find.text('242 Mission Hill Ave'), findsOneWidget);
      expect(find.text('2 items'), findsOneWidget);
      expect(find.text('Lowest price'), findsOneWidget);
      expect(find.text('Your unit'), findsOneWidget);
      expect(find.text('Unit 2 (yours)'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Desk lamp')).dy, lessThanOrEqualTo(tester.getTopLeft(find.text('Bed frame')).dy));
    });

    testWidgets('search and unit chips filter the grid (FR-41, FR-13)', (tester) async {
      await pumpBrowse(tester);

      await tester.enterText(find.byType(TextField), 'bed');
      await tester.pump();
      expect(find.text('Bed frame'), findsOneWidget);
      expect(find.text('Desk lamp'), findsNothing);

      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Unit 1'));
      await tester.pump();
      expect(find.text('1 item'), findsOneWidget);
      expect(find.text('Desk lamp'), findsOneWidget);
    });

    testWidgets('sort sheet changes the order and can remember it (FR-17)', (tester) async {
      await pumpBrowse(tester);

      await tester.tap(find.text('Lowest price'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('High to low'));
      await tester.tap(find.text('Remember my choice'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(find.text('Highest price'), findsOneWidget);
      verify(profiles.saveBrowseSort(buyerId, const BrowseSort(BrowseSortField.price, SortOrder.descending)));
    });

    testWidgets('tapping a card opens the item', (tester) async {
      await pumpBrowse(tester);
      await tester.tap(find.text('Bed frame'));
      await tester.pumpAndSettle();
      expect(find.text('detail bed'), findsOneWidget);
    });

    testWidgets('asks for an address when not moving in anywhere', (tester) async {
      await pumpBrowse(tester, handoffs: const []);
      expect(find.text('Where are you moving in?'), findsOneWidget);
    });

    testWidgets('empty building and no-match messages', (tester) async {
      await pumpBrowse(tester, items: const []);
      expect(find.textContaining('Nothing is listed at this address yet'), findsOneWidget);
    });
  });

  group('ItemDetailScreen (wireframe 06)', () {
    late StreamController<Item?> itemStream;

    setUp(() {
      itemStream = StreamController<Item?>.broadcast();
      when(browse.watchItem('bed')).thenAnswer((_) => itemStream.stream);
      when(browse.seller('seller'))
          .thenAnswer((_) async => const PublicProfile(id: 'seller', name: 'Maya C.', verified: true));
    });

    tearDown(() => itemStream.close());

    Future<void> pumpDetail(WidgetTester tester, {String? ownUnitId = 'addr_2', Item? item}) async {
      phoneSize(tester);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(
              create: (_) => ItemDetailController(browse, listing, reports, itemId: 'bed', userId: buyerId),
            ),
            ChangeNotifierProvider(
              create: (_) => BuyerRequestController(
                MockRequestService(),
                itemId: 'bed',
                buyerId: buyerId,
                buyerName: 'Arjun R.',
              ),
            ),
          ],
          child: MaterialApp(theme: AppTheme.light, home: ItemDetailScreen(ownUnitId: ownUnitId)),
        ),
      );
      itemStream.add(item ?? listed('bed', title: 'Full-size bed frame', priceCents: 4000, description: 'Metal frame.'));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the item, the seller, and the move-out time in Boston', (tester) async {
      await pumpDetail(tester);

      expect(find.text('Full-size bed frame'), findsOneWidget);
      expect(find.text(r'$40'), findsOneWidget);
      expect(find.text('Desk'), findsOneWidget, reason: 'the category');
      expect(find.text('Good condition'), findsOneWidget);
      expect(find.text('In your unit'), findsOneWidget);
      expect(find.text('Maya C.'), findsOneWidget);
      expect(find.text('Verified Northeastern'), findsOneWidget);
      expect(find.text('Moving out Aug 31, 6:00 PM Boston'), findsOneWidget);
      expect(find.text('Message Maya'), findsOneWidget);
      expect(find.text(r'Buy for $40'), findsOneWidget);
    });

    testWidgets('an Other item shows what the seller typed as its category', (tester) async {
      await pumpDetail(tester,
          item: listed('bike', title: 'Road bike', category: ItemCategory.other, otherCategory: 'Bike'));
      expect(find.text('Bike'), findsOneWidget);
      expect(find.text('Other'), findsNothing);
    });

    testWidgets('other units say carry within the building', (tester) async {
      await pumpDetail(tester, ownUnitId: 'addr_9');
      expect(find.text('Unit 2. Carry within the building'), findsOneWidget);
    });

    testWidgets('More photos sends a request with the note (FR-12)', (tester) async {
      when(listing.requestMorePhotos(any, buyerId: anyNamed('buyerId'), note: anyNamed('note'))).thenAnswer(
        (_) async => PhotoRequest(id: 'r1', itemId: 'bed', sellerId: 'seller', buyerId: buyerId, createdAt: testNow),
      );
      await pumpDetail(tester);

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('More photos'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'the slats');
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();

      verify(listing.requestMorePhotos(any, buyerId: buyerId, note: 'the slats')).called(1);
      expect(find.text('Photos asked'), findsOneWidget);
      expect(find.textContaining("We'll tell you when Maya adds them"), findsOneWidget);
    });

    testWidgets('says the item is gone when it sells while open', (tester) async {
      await pumpDetail(tester);
      itemStream.add(listed('bed', status: ItemStatus.sold));
      await tester.pumpAndSettle();
      expect(find.text('This item is no longer available.'), findsOneWidget);
    });

    testWidgets('hides buy and photo buttons on your own listing', (tester) async {
      phoneSize(tester);
      when(browse.watchItem('mine')).thenAnswer((_) => Stream.value(listed('mine', sellerId: buyerId)));
      when(browse.seller(buyerId)).thenAnswer((_) async => null);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(
              create: (_) => ItemDetailController(browse, listing, reports, itemId: 'mine', userId: buyerId),
            ),
            ChangeNotifierProvider(
              create: (_) => BuyerRequestController(
                MockRequestService(),
                itemId: 'mine',
                buyerId: buyerId,
                buyerName: 'Arjun R.',
              ),
            ),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const ItemDetailScreen(ownUnitId: 'addr_2')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('More photos'), findsNothing);
      expect(find.textContaining('Buy for'), findsNothing);
    });
  });

  group('ItemDetailScreen with requests and chat (FR-19, FR-36)', () {
    late MockRequestService requests;
    late MockChatService chats;

    setUp(() {
      requests = MockRequestService();
      chats = MockChatService();
      when(browse.seller('seller'))
          .thenAnswer((_) async => const PublicProfile(id: 'seller', name: 'Maya C.', verified: true));
    });

    Future<void> pump(WidgetTester tester, {required Stream<Item?> item, Request? mine}) async {
      phoneSize(tester);
      when(browse.watchItem('bed')).thenAnswer((_) => item);
      when(requests.watchMine('bed', buyerId)).thenAnswer((_) => Stream.value(mine));
      final router = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => MultiProvider(
            providers: [
              ChangeNotifierProvider(
                create: (_) => ItemDetailController(browse, listing, reports, itemId: 'bed', userId: buyerId),
              ),
              ChangeNotifierProvider(
                create: (_) =>
                    BuyerRequestController(requests, itemId: 'bed', buyerId: buyerId, buyerName: 'Arjun R.'),
              ),
            ],
            child: const ItemDetailScreen(ownUnitId: 'addr_2'),
          ),
        ),
        GoRoute(path: '/chat/:id', builder: (_, s) => Text('chat ${s.pathParameters['id']}')),
      ]);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            Provider<ChatService>.value(value: chats),
          ],
          child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a buyer in line sees their place and can leave the line', (tester) async {
      // The item is held for someone else, so the rules refuse to show it.
      await pump(
        tester,
        item: Stream.error(Exception('permission-denied')),
        mine: testRequest(buyerId: buyerId, status: RequestStatus.queued, queuePosition: 2, dealId: 'deal1'),
      );

      expect(find.text("You're number 2 in line"), findsOneWidget);
      expect(find.text('Full-size bed frame'), findsOneWidget);
      expect(find.text('This item is no longer available.'), findsNothing);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Leave the line'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Leave the line'));
      await tester.pumpAndSettle();
      verify(requests.withdraw(any, buyerId: buyerId)).called(1);
    });

    testWidgets('the buyer an item is held for still sees it, with their deal (FR-18)', (tester) async {
      final held = listed('bed', title: 'Full-size bed frame', priceCents: 4000, status: ItemStatus.accepted)
        ..acceptedBuyerId = buyerId;
      await pump(
        tester,
        item: Stream.value(held),
        mine: testRequest(buyerId: buyerId, status: RequestStatus.accepted, dealId: 'deal1'),
      );

      expect(find.text('Full-size bed frame'), findsOneWidget);
      expect(find.text('Confirm or pass'), findsOneWidget);
      expect(find.text('Message Maya'), findsOneWidget);
      expect(find.text('More photos'), findsNothing, reason: 'photos are asked for only while listed');
    });

    testWidgets('an item accepted for someone else is gone', (tester) async {
      final other = listed('bed', status: ItemStatus.accepted)..acceptedBuyerId = 'someone';
      await pump(tester, item: Stream.value(other));
      expect(find.text('This item is no longer available.'), findsOneWidget);
    });

    testWidgets('Message opens the chat with the seller (US-8)', (tester) async {
      when(chats.startAsBuyer(
        item: anyNamed('item'),
        buyerId: buyerId,
        buyerName: 'Arjun R.',
        sellerName: 'Maya C.',
      )).thenAnswer((_) async => 'bed_$buyerId');
      await pump(tester, item: Stream.value(listed('bed', title: 'Full-size bed frame')));

      await tester.tap(find.text('Message Maya'));
      await tester.pumpAndSettle();
      expect(find.text('chat bed_$buyerId'), findsOneWidget);
    });

    testWidgets("Message explains when it can't open the chat", (tester) async {
      when(chats.startAsBuyer(
        item: anyNamed('item'),
        buyerId: anyNamed('buyerId'),
        buyerName: anyNamed('buyerName'),
        sellerName: anyNamed('sellerName'),
      )).thenThrow(const AppException('Add the address you are moving into before messaging a seller.'));
      await pump(tester, item: Stream.value(listed('bed')));

      await tester.tap(find.text('Message Maya'));
      await tester.pumpAndSettle();
      expect(find.text('Add the address you are moving into before messaging a seller.'), findsOneWidget);
    });
  });

  group('Reporting a listing (FR-31)', () {
    Report filed(ReportReason reason, String? details) => Report(
          id: 'bed_$buyerId',
          itemId: 'bed',
          sellerId: 'seller',
          addressId: 'addr',
          itemTitle: 'Bed frame',
          reporterId: buyerId,
          reason: reason,
          details: details,
          createdAt: testNow,
        );

    Future<void> pump(WidgetTester tester, {Item? item}) async {
      phoneSize(tester);
      when(browse.watchItem('bed')).thenAnswer((_) => Stream.value(item ?? listed('bed', title: 'Bed frame')));
      when(browse.seller(any)).thenAnswer((_) async => const PublicProfile(id: 'seller', name: 'Maya C.'));
      final router = GoRouter(initialLocation: '/item', routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Browse home')),
          routes: [
            GoRoute(
              path: 'item',
              builder: (_, _) => MultiProvider(
                providers: [
                  ChangeNotifierProvider(
                    create: (_) => ItemDetailController(browse, listing, reports, itemId: 'bed', userId: buyerId),
                  ),
                  ChangeNotifierProvider(
                    create: (_) => BuyerRequestController(
                      MockRequestService(),
                      itemId: 'bed',
                      buyerId: buyerId,
                      buyerName: 'Arjun R.',
                    ),
                  ),
                ],
                child: const ItemDetailScreen(ownUnitId: 'addr_2'),
              ),
            ),
          ],
        ),
      ]);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: auth,
          child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder reportButton() => find.widgetWithText(FilledButton, 'Report');

    testWidgets('the flag reports the listing with a reason, then goes back', (tester) async {
      when(reports.reportListing(any, reporterId: buyerId, reason: ReportReason.doesNotMatchPhotos, details: null))
          .thenAnswer((_) async => filed(ReportReason.doesNotMatchPhotos, null));
      await pump(tester);

      await tester.tap(find.byTooltip('Report this listing'));
      await tester.pumpAndSettle();
      expect(find.textContaining("The seller won't see who reported it"), findsOneWidget);
      expect(tester.widget<FilledButton>(reportButton()).onPressed, isNull, reason: 'no reason picked yet');

      await tester.tap(find.text("It doesn't match the photos"));
      await tester.pump();
      await tester.tap(reportButton());
      await tester.pumpAndSettle();

      verify(reports.reportListing(any, reporterId: buyerId, reason: ReportReason.doesNotMatchPhotos, details: null))
          .called(1);
      expect(find.text('Thanks for reporting. This listing is hidden while we review it.'), findsOneWidget);
      expect(find.text('Browse home'), findsOneWidget);
    });

    testWidgets('"Something else" needs a few words first', (tester) async {
      when(reports.reportListing(any,
              reporterId: anyNamed('reporterId'), reason: anyNamed('reason'), details: anyNamed('details')))
          .thenAnswer((_) async => filed(ReportReason.other, 'Listed twice.'));
      await pump(tester);

      await tester.tap(find.byTooltip('Report this listing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Something else'));
      await tester.pump();
      expect(tester.widget<FilledButton>(reportButton()).onPressed, isNull);
      expect(find.text("What's wrong?"), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Listed twice.');
      await tester.pump();
      await tester.tap(reportButton());
      await tester.pumpAndSettle();
      verify(reports.reportListing(any, reporterId: buyerId, reason: ReportReason.other, details: 'Listed twice.'))
          .called(1);
    });

    testWidgets('cancel sends nothing; a failed report says why and stays on the item', (tester) async {
      when(reports.reportListing(any,
              reporterId: anyNamed('reporterId'), reason: anyNamed('reason'), details: anyNamed('details')))
          .thenThrow(const AppException('You already reported this listing.'));
      await pump(tester);

      await tester.tap(find.byTooltip('Report this listing'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
      await tester.pumpAndSettle();
      verifyNever(reports.reportListing(any,
          reporterId: anyNamed('reporterId'), reason: anyNamed('reason'), details: anyNamed('details')));

      await tester.tap(find.byTooltip('Report this listing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text("It's spam or a duplicate"));
      await tester.pump();
      await tester.tap(reportButton());
      await tester.pumpAndSettle();
      expect(find.text('You already reported this listing.'), findsOneWidget);
      expect(find.text('Bed frame'), findsOneWidget);
    });

    testWidgets('no flag on your own listing', (tester) async {
      await pump(tester, item: listed('bed', sellerId: buyerId));
      expect(find.byTooltip('Report this listing'), findsNothing);
    });

    testWidgets('no flag on an item held for you: it is no longer listed', (tester) async {
      await pump(tester, item: listed('bed', status: ItemStatus.accepted)..acceptedBuyerId = buyerId);
      expect(find.byTooltip('Report this listing'), findsNothing);
    });
  });
}
