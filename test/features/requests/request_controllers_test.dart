import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/data/models/request_sort.dart';
import 'package:handoff/features/requests/controllers/buyer_request_controller.dart';
import 'package:handoff/features/requests/controllers/offer_accepted_controller.dart';
import 'package:handoff/features/requests/controllers/requests_controller.dart';
import 'package:mockito/mockito.dart';

import '../../helpers.dart';
import '../../mocks.dart';

void main() {
  late MockRequestService requests;
  late MockDealService deals;

  setUp(() {
    requests = MockRequestService();
    deals = MockDealService();
    when(deals.now()).thenReturn(testNow.add(const Duration(hours: 1)));
  });

  group('BuyerRequestController (FR-15, FR-16)', () {
    late StreamController<Request?> mine;

    setUp(() {
      mine = StreamController<Request?>();
      when(requests.watchMine('i1', 'u2')).thenAnswer((_) => mine.stream);
      addTearDown(() => unawaited(mine.close()));
    });

    BuyerRequestController newController() {
      final c = BuyerRequestController(requests, itemId: 'i1', buyerId: 'u2', buyerName: 'Arjun R.');
      addTearDown(c.dispose);
      return c;
    }

    test('starts loading, then can send once nothing is sent yet', () async {
      final c = newController();
      expect(c.canSend, isFalse);
      mine.add(null);
      await pumpEventQueue();
      expect(c.canSend, isTrue);
    });

    test('send passes the buyer name and shows the new request', () async {
      when(requests.sendRequest(
        item: anyNamed('item'),
        buyerId: anyNamed('buyerId'),
        buyerName: anyNamed('buyerName'),
        type: anyNamed('type'),
        offerCents: anyNamed('offerCents'),
        message: anyNamed('message'),
      )).thenAnswer((_) async => testRequest(type: RequestType.offer, amountCents: 3000));
      final c = newController();
      mine.add(null);
      await pumpEventQueue();

      expect(await c.send(testItem(published: true), type: RequestType.offer, offerCents: 3000, message: 'Hi'), isTrue);
      verify(requests.sendRequest(
        item: anyNamed('item'),
        buyerId: 'u2',
        buyerName: 'Arjun R.',
        type: RequestType.offer,
        offerCents: 3000,
        message: 'Hi',
      )).called(1);
      expect(c.request?.currentAmountCents(), 3000);
      expect(c.canSend, isFalse);
    });

    test('answers a counter, withdraws, and shows errors', () async {
      final c = newController();
      final countered = testRequest()..counter(3800, null, testNow);
      mine.add(countered);
      await pumpEventQueue();

      await c.acceptCounter();
      verify(requests.acceptCounter(countered, buyerId: 'u2')).called(1);
      await c.reoffer(3500, 'ok?');
      verify(requests.reoffer(countered, buyerId: 'u2', amountCents: 3500, message: 'ok?')).called(1);

      when(requests.withdraw(any, buyerId: anyNamed('buyerId')))
          .thenThrow(const AppException('No connection.', kind: AppErrorKind.network));
      expect(await c.withdraw(), isFalse);
      expect(c.error?.message, 'No connection.');
      c.clearError();
      expect(c.error, isNull);
    });

    test('nothing to answer without a request', () async {
      final c = newController();
      mine.add(null);
      await pumpEventQueue();
      expect(await c.withdraw(), isFalse);
      verifyNever(requests.withdraw(any, buyerId: anyNamed('buyerId')));
    });
  });

  group('RequestsController (FR-16 to FR-19)', () {
    late MockListingService listings;
    late MockProfileService profile;
    late StreamController<Item?> itemStream;
    late StreamController<List<Request>> requestStream;
    late StreamController<Deal?> dealStream;

    setUp(() {
      listings = MockListingService();
      profile = MockProfileService();
      itemStream = StreamController<Item?>.broadcast();
      requestStream = StreamController<List<Request>>.broadcast();
      dealStream = StreamController<Deal?>.broadcast();
      when(listings.watchItem('i1')).thenAnswer((_) => itemStream.stream);
      when(requests.watchForItem('i1', sellerId: 'u1')).thenAnswer((_) => requestStream.stream);
      when(deals.watchDeal('deal1')).thenAnswer((_) => dealStream.stream);
      addTearDown(() => unawaited(itemStream.close()));
      addTearDown(() => unawaited(requestStream.close()));
      addTearDown(() => unawaited(dealStream.close()));
    });

    RequestsController newController({RequestSort? saved}) {
      final c = RequestsController(requests, deals, listings, profile,
          itemId: 'i1', sellerId: 'u1', sellerName: 'Maya C.', savedSort: saved);
      addTearDown(c.dispose);
      return c;
    }

    final requestList = [
      testRequest(id: 'low', amountCents: 3000, createdAt: testNow),
      testRequest(id: 'high', amountCents: 4000, createdAt: testNow.add(const Duration(minutes: 1))),
      testRequest(id: 'gone', status: RequestStatus.withdrawn),
    ];

    test('lists pending requests, highest offer first', () async {
      final c = newController();
      expect(c.loading, isTrue);
      itemStream.add(testItem(published: true));
      requestStream.add(requestList);
      await pumpEventQueue();

      expect(c.loading, isFalse);
      expect(c.pending.map((r) => r.id), ['high', 'low']);
      expect(c.activeCount, 2);
      expect(c.canAccept, isTrue);
      expect(c.deal, isNull);
    });

    test('changing and remembering the sort (FR-17)', () async {
      final c = newController();
      itemStream.add(testItem(published: true));
      requestStream.add(requestList);
      await pumpEventQueue();

      const newest = RequestSort(RequestSortField.newest, SortOrder.ascending);
      await c.setSort(newest, remember: true);
      expect(c.pending.map((r) => r.id), ['low', 'high']);
      verify(profile.saveRequestSort('u1', newest)).called(1);

      await c.setSort(RequestSort.standard, remember: false);
      verify(profile.saveRequestSort('u1', null)).called(1);

      final remembered = newController(saved: newest);
      expect([remembered.sort, remembered.remember], [newest, true]);
    });

    test('an accepted item shows the deal and who is next in line (FR-19)', () async {
      final c = newController();
      itemStream.add(testItem(published: true)..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'deal1', now: testNow));
      requestStream.add([
        testRequest(status: RequestStatus.accepted, dealId: 'deal1'),
        testRequest(id: 'r3', status: RequestStatus.queued, queuePosition: 2),
        testRequest(id: 'r2', status: RequestStatus.queued, queuePosition: 1),
      ]);
      await pumpEventQueue();
      dealStream.add(testDeal(queued: ['r2', 'r3']));
      await pumpEventQueue();

      expect(c.deal?.id, 'deal1');
      expect(c.accepted?.id, 'r1');
      expect(c.nextInLine.map((r) => r.id), ['r2', 'r3']);
      expect(c.canAccept, isFalse);
      verifyNever(deals.timeOutIfOverdue(any, userId: anyNamed('userId')));
    });

    test('an overdue deal is timed out once, so the seller can pick again (FR-20)', () async {
      when(deals.now()).thenReturn(testNow.add(const Duration(hours: 25)));
      when(deals.timeOutIfOverdue(any, userId: anyNamed('userId'))).thenAnswer((_) async => true);
      final c = newController();
      itemStream.add(testItem(published: true)..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'deal1', now: testNow));
      requestStream.add(const []);
      await pumpEventQueue();
      dealStream
        ..add(testDeal())
        ..add(testDeal());
      await pumpEventQueue();

      verify(deals.timeOutIfOverdue(any, userId: 'u1')).called(1);
      expect(c.busy, isFalse);
    });

    test('counter, accept, and cancel go through the services', () async {
      when(requests.accept(any,
              sellerId: anyNamed('sellerId'), sellerName: anyNamed('sellerName'), advanceCents: anyNamed('advanceCents')))
          .thenAnswer((_) async => testDeal(advanceCents: 1000));
      final c = newController();
      itemStream.add(testItem(published: true));
      requestStream.add(requestList);
      await pumpEventQueue();

      await c.counter(requestList.first, 3500, 'How about this?');
      verify(requests.counter(requestList.first, sellerId: 'u1', amountCents: 3500, message: 'How about this?')).called(1);

      expect(await c.accept(requestList[1], 1000), isTrue);
      verify(requests.accept(requestList[1], sellerId: 'u1', sellerName: 'Maya C.', advanceCents: 1000)).called(1);

      expect(await c.cancelDeal('Changed plans'), isTrue);
      verify(deals.cancel(any, userId: 'u1', reason: 'Changed plans')).called(1);
    });

    test('a failed accept shows why', () async {
      when(requests.accept(any,
              sellerId: anyNamed('sellerId'), sellerName: anyNamed('sellerName'), advanceCents: anyNamed('advanceCents')))
          .thenThrow(const AppException('This request is no longer open.', kind: AppErrorKind.validation));
      final c = newController();
      itemStream.add(testItem(published: true));
      requestStream.add(requestList);
      await pumpEventQueue();

      expect(await c.accept(requestList.first, 0), isFalse);
      expect(c.error?.message, 'This request is no longer open.');
      expect(await c.cancelDeal(null), isFalse, reason: 'no deal to cancel');
    });

    test('a load error is shown', () async {
      final c = newController();
      requestStream.addError(Exception('offline'));
      await pumpEventQueue();
      expect(c.error?.canRetry, isTrue);
      expect(c.loading, isFalse);
    });
  });

  group('OfferAcceptedController (FR-20, FR-42)', () {
    late StreamController<Deal?> dealStream;

    setUp(() {
      dealStream = StreamController<Deal?>();
      when(deals.watchDeal('deal1')).thenAnswer((_) => dealStream.stream);
      addTearDown(() => unawaited(dealStream.close()));
    });

    OfferAcceptedController newController({String userId = 'u2'}) {
      final c = OfferAcceptedController(deals, dealId: 'deal1', userId: userId);
      addTearDown(c.dispose);
      return c;
    }

    test('the buyer can confirm, pass, or cancel while the window is open', () async {
      final c = newController();
      dealStream.add(testDeal());
      await pumpEventQueue();

      expect([c.loading, c.isBuyer, c.windowOpen], [false, true, true]);
      await c.confirm();
      verify(deals.confirmZeroAdvance(any, buyerId: 'u2')).called(1);
      await c.pass();
      verify(deals.pass(any, buyerId: 'u2')).called(1);
      await c.cancel(null);
      verify(deals.cancel(any, userId: 'u2', reason: null)).called(1);
    });

    test('an overdue deal is timed out once', () async {
      when(deals.now()).thenReturn(testNow.add(const Duration(hours: 30)));
      when(deals.timeOutIfOverdue(any, userId: anyNamed('userId'))).thenAnswer((_) async => true);
      final c = newController();
      dealStream
        ..add(testDeal())
        ..add(testDeal());
      await pumpEventQueue();
      verify(deals.timeOutIfOverdue(any, userId: 'u2')).called(1);
      expect(c.windowOpen, isFalse);
    });

    test('errors and a missing deal are shown', () async {
      when(deals.pass(any, buyerId: anyNamed('buyerId')))
          .thenThrow(const AppException('This deal is past the confirmation step.', kind: AppErrorKind.validation));
      final c = newController();
      dealStream.add(testDeal());
      await pumpEventQueue();
      expect(await c.pass(), isFalse);
      expect(c.error?.message, 'This deal is past the confirmation step.');

      dealStream.add(null);
      await pumpEventQueue();
      expect(c.deal, isNull);
      expect(await c.confirm(), isFalse);
    });
  });
}
