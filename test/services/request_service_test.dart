import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/services/request_service.dart';
import 'package:mockito/mockito.dart';

import '../fakes.dart';
import '../helpers.dart';
import '../mocks.dart';

Matcher throwsKind(AppErrorKind kind) => throwsA(isA<AppException>().having((e) => e.kind, 'kind', kind));

void main() {
  late MockRequestRepository requests;
  late MockHandoffRepository handoffs;
  late FakeDealRepository deals;
  late RequestService service;

  final buyerHandoff = testHandoff(id: 'h-u2', userId: 'u2', role: HandoffRole.movingIn, moveDate: DateTime.utc(2026, 9, 1, 16));

  RequestService at(DateTime now) =>
      RequestService(requests: requests, deals: deals, handoffs: handoffs, clock: () => now);

  setUp(() {
    requests = MockRequestRepository();
    handoffs = MockHandoffRepository();
    deals = FakeDealRepository();
    service = at(testNow);
    when(handoffs.findActiveAtAddress('u2', testAddressId, HandoffRole.movingIn)).thenAnswer((_) async => buyerHandoff);
    when(requests.findActiveForBuyer(any, any)).thenAnswer((_) async => null);
    when(requests.create(any)).thenAnswer((_) async => 'r-new');
  });

  group('sendRequest (FR-15)', () {
    test('"Buy" asks for the listed price and copies what the seller needs to see', () async {
      final request = await service.sendRequest(
        item: testItem(published: true),
        buyerId: 'u2',
        buyerName: 'Arjun R.',
        type: RequestType.buy,
        message: '  Is it sturdy?  ',
      );

      final saved = verify(requests.create(captureAny)).captured.single as Request;
      expect(saved.currentAmountCents(), 4000);
      expect(saved.message, 'Is it sturdy?');
      expect([saved.sellerId, saved.buyerHandoffId, saved.buyerUnitLabel, saved.isSameUnit],
          ['u1', 'h-u2', 'Unit 2', true]);
      expect([saved.buyerName, saved.itemTitle, saved.status], ['Arjun R.', 'Full-size bed frame', RequestStatus.open]);
      expect(request.id, 'r-new');
    });

    test('"Offer a price" uses the offered amount; a free item is asked for at \$0', () async {
      await service.sendRequest(
        item: testItem(published: true),
        buyerId: 'u2',
        buyerName: 'Arjun R.',
        type: RequestType.offer,
        offerCents: 3000,
      );
      expect((verify(requests.create(captureAny)).captured.single as Request).currentAmountCents(), 3000);

      final free = testItem(published: true)..setFree(true);
      await service.sendRequest(item: free, buyerId: 'u2', buyerName: 'A', type: RequestType.buy);
      expect((verify(requests.create(captureAny)).captured.single as Request).currentAmountCents(), 0);
      await expectLater(
        service.sendRequest(item: free, buyerId: 'u2', buyerName: 'A', type: RequestType.offer, offerCents: 100),
        throwsKind(AppErrorKind.validation),
      );
    });

    test('is refused for your own item, an unlisted item, or a bad amount or message', () async {
      final item = testItem(published: true);
      Future<Request> send({String buyer = 'u2', Item? on, RequestType type = RequestType.offer, int? cents = 3000, String? message}) =>
          service.sendRequest(item: on ?? item, buyerId: buyer, buyerName: 'A', type: type, offerCents: cents, message: message);

      await expectLater(send(buyer: 'u1'), throwsKind(AppErrorKind.validation));
      await expectLater(send(on: testItem()), throwsKind(AppErrorKind.validation));
      await expectLater(send(cents: null), throwsKind(AppErrorKind.validation));
      await expectLater(send(cents: -1), throwsKind(AppErrorKind.validation));
      await expectLater(send(message: 'x' * 201), throwsKind(AppErrorKind.validation));
      verifyNever(requests.create(any));
    });

    test('needs a move-in to that address, and only one request per item', () async {
      final item = testItem(published: true);
      await expectLater(
        service.sendRequest(item: item, buyerId: 'u9', buyerName: 'A', type: RequestType.buy),
        throwsKind(AppErrorKind.validation),
      );
      when(requests.findActiveForBuyer('i1', 'u2')).thenAnswer((_) async => testRequest());
      await expectLater(
        service.sendRequest(item: item, buyerId: 'u2', buyerName: 'A', type: RequestType.buy),
        throwsKind(AppErrorKind.validation),
      );
      verifyNever(requests.create(any));
    });
  });

  group('counters (FR-16)', () {
    test('the seller counters; the buyer takes it or offers again', () async {
      final r = testRequest(type: RequestType.offer, amountCents: 3000);
      await service.counter(r, sellerId: 'u1', amountCents: 3500, message: 'How about this?');
      expect([r.status, r.currentAmountCents()], [RequestStatus.countered, 3500]);

      await service.acceptCounter(r, buyerId: 'u2');
      expect([r.status, r.currentAmountCents()], [RequestStatus.open, 3500]);

      await service.counter(r, sellerId: 'u1', amountCents: 3800);
      await service.reoffer(r, buyerId: 'u2', amountCents: 3600);
      expect(r.currentAmountCents(), 3600);
      verify(requests.update(r)).called(4);
    });

    test('only the right person can answer', () async {
      final r = testRequest();
      await expectLater(service.counter(r, sellerId: 'u2', amountCents: 1), throwsKind(AppErrorKind.permission));
      await expectLater(service.acceptCounter(r, buyerId: 'u1'), throwsKind(AppErrorKind.permission));
      await expectLater(service.acceptCounter(r, buyerId: 'u2'), throwsKind(AppErrorKind.validation));
      await expectLater(
        service.counter(testRequest(status: RequestStatus.withdrawn), sellerId: 'u1', amountCents: 1),
        throwsKind(AppErrorKind.validation),
      );
    });
  });

  group('withdraw', () {
    test('an open request is withdrawn', () async {
      deals.store.put(requests: [testRequest()]);
      await service.withdraw(testRequest(), buyerId: 'u2');
      expect(deals.store.request('r1').status, RequestStatus.withdrawn);
    });

    test('a request in line also leaves the line', () async {
      final queued = testRequest(id: 'r2', status: RequestStatus.queued, queuePosition: 1, dealId: 'deal1');
      deals.store.put(requests: [queued], deal: testDeal(queued: ['r2', 'r3']));

      await service.withdraw(queued, buyerId: 'u2');

      expect(deals.store.request('r2').status, RequestStatus.withdrawn);
      expect(deals.store.deal('deal1').queuedRequestIds, ['r3']);
    });

    test('an accepted request cannot be withdrawn', () async {
      await expectLater(
        service.withdraw(testRequest(status: RequestStatus.accepted), buyerId: 'u2'),
        throwsKind(AppErrorKind.validation),
      );
    });
  });

  group('accept (FR-18, FR-19, FR-21)', () {
    void seed({Item? item}) {
      final others = [
        testRequest(id: 'r3', buyerId: 'u4', createdAt: testNow.add(const Duration(minutes: 5))),
        testRequest(id: 'r2', buyerId: 'u3', createdAt: testNow.add(const Duration(minutes: 1))),
        testRequest(id: 'r4', buyerId: 'u5', status: RequestStatus.withdrawn),
      ];
      deals.store.put(item: item ?? testItem(published: true), requests: [testRequest(), ...others]);
      when(requests.findForItem('i1', sellerId: 'u1')).thenAnswer(
        (_) async => [testRequest(), others[1], others[0], others[2]],
      );
    }

    test('creates the deal, hides the item, and queues the others first come first served', () async {
      seed();

      final deal = await service.accept(testRequest(), sellerId: 'u1', sellerName: 'Maya C.', advanceCents: 1000);

      expect(deal.status, DealStatus.awaitingConfirmation);
      expect([deal.agreedPriceCents, deal.advance.requestedCents, deal.buyerId], [4000, 1000, 'u2']);
      expect(deal.confirmBy, testNow.add(const Duration(hours: 24)));
      expect(deal.windowEndsAtMoveOut, isFalse);
      expect(deal.queuedRequestIds, ['r2', 'r3']);
      expect([deal.itemTitle, deal.sellerName, deal.buyerName], ['Full-size bed frame', 'Maya C.', 'Arjun R.']);

      final store = deals.store;
      expect(store.item('i1').status, ItemStatus.accepted);
      expect(store.item('i1').acceptedBuyerId, 'u2');
      expect(store.request('r1').status, RequestStatus.accepted);
      expect([store.request('r2').status, store.request('r2').queuePosition], [RequestStatus.queued, 1]);
      expect(store.request('r3').queuePosition, 2);
      expect(store.request('r4').status, RequestStatus.withdrawn);
      expect(store.deals.keys, [deal.id]);
    });

    test('close to move-out, the window ends at move-out (FR-20)', () async {
      seed();
      final deal = await at(DateTime.utc(2026, 8, 31, 12))
          .accept(testRequest(), sellerId: 'u1', sellerName: 'Maya C.', advanceCents: 0);
      expect(deal.confirmBy, DateTime.utc(2026, 8, 31, 22));
      expect(deal.windowEndsAtMoveOut, isTrue);
    });

    test('nothing changes when the advance is above the price or the item is gone', () async {
      seed();
      await expectLater(
        service.accept(testRequest(), sellerId: 'u1', sellerName: 'M', advanceCents: 4001),
        throwsKind(AppErrorKind.validation),
      );
      expect(deals.store.deals, isEmpty);
      expect(deals.store.item('i1').status, ItemStatus.available);
      expect(deals.store.request('r2').status, RequestStatus.open);

      seed(item: testItem(published: true)..remove(testNow));
      await expectLater(
        service.accept(testRequest(), sellerId: 'u1', sellerName: 'M', advanceCents: 0),
        throwsKind(AppErrorKind.validation),
      );
      await expectLater(
        at(DateTime.utc(2026, 9, 1)).accept(testRequest(), sellerId: 'u1', sellerName: 'M', advanceCents: 0),
        throwsKind(AppErrorKind.validation),
      );
    });

    test('a countered request waits for the buyer first', () async {
      seed();
      deals.store.put(requests: [testRequest()..counter(4500, null, testNow)]);
      await expectLater(
        service.accept(testRequest(), sellerId: 'u1', sellerName: 'M', advanceCents: 0),
        throwsA(isA<AppException>().having((e) => e.message, 'message', contains('counter'))),
      );
    });
  });

  test('watchMine and nextInLine', () async {
    when(requests.watchForBuyer('u2')).thenAnswer((_) => Stream.value([
          testRequest(id: 'old', status: RequestStatus.withdrawn),
          testRequest(id: 'live'),
        ]));
    expect((await service.watchMine('i1', 'u2').first)?.id, 'live');
    expect((await service.watchActiveForBuyer('u2').first).map((r) => r.id), ['live']);

    final line = RequestService.nextInLine([
      testRequest(id: 'b', status: RequestStatus.queued, queuePosition: 2),
      testRequest(id: 'x'),
      testRequest(id: 'a', status: RequestStatus.queued, queuePosition: 1),
    ]);
    expect(line.map((r) => r.id), ['a', 'b']);
  });
}
