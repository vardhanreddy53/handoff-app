import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/cancellation.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/offer.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/services/deal_service.dart';

import '../fakes.dart';
import '../helpers.dart';

Matcher throwsKind(AppErrorKind kind) => throwsA(isA<AppException>().having((e) => e.kind, 'kind', kind));

void main() {
  late FakeDealRepository deals;
  final later = testNow.add(const Duration(hours: 2));

  DealService at(DateTime now) => DealService(deals: deals, clock: () => now);

  /// An accepted item, its deal, the accepted request, and two requests in line.
  void seed({int advanceCents = 0, DealStatus status = DealStatus.awaitingConfirmation, ItemStatus? itemStatus}) {
    final item = testItem(published: true)..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'deal1', now: testNow);
    if (itemStatus != null) item.status = itemStatus;
    deals.store.put(
      item: item,
      deal: testDeal(advanceCents: advanceCents, status: status, queued: ['r2', 'r3']),
      requests: [
        testRequest(status: RequestStatus.accepted),
        testRequest(id: 'r2', buyerId: 'u3', status: RequestStatus.queued, queuePosition: 1, dealId: 'deal1'),
        testRequest(id: 'r3', buyerId: 'u4', status: RequestStatus.queued, queuePosition: 2, dealId: 'deal1'),
      ],
    );
  }

  setUp(() => deals = FakeDealRepository());

  group('confirmZeroAdvance (FR-20, FR-21)', () {
    test('sells the item to the buyer and closes the line', () async {
      seed();
      await at(later).confirmZeroAdvance(testDeal(), buyerId: 'u2');

      final store = deals.store;
      expect(store.deal('deal1').status, DealStatus.sold);
      expect(store.deal('deal1').queuedRequestIds, isEmpty);
      expect(store.item('i1').status, ItemStatus.sold);
      expect(store.request('r1').status, RequestStatus.confirmed);
      expect([store.request('r2').status, store.request('r3').status], [RequestStatus.closed, RequestStatus.closed]);
    });

    test('is refused with an advance to send, after the deadline, or for the seller', () async {
      seed(advanceCents: 1000);
      await expectLater(at(later).confirmZeroAdvance(testDeal(), buyerId: 'u2'), throwsKind(AppErrorKind.validation));

      seed();
      await expectLater(
        at(testNow.add(const Duration(hours: 25))).confirmZeroAdvance(testDeal(), buyerId: 'u2'),
        throwsA(isA<AppException>().having((e) => e.message, 'message', contains("Time's up"))),
      );
      await expectLater(at(later).confirmZeroAdvance(testDeal(), buyerId: 'u1'), throwsKind(AppErrorKind.permission));
      expect(deals.store.item('i1').status, ItemStatus.accepted, reason: 'nothing was written');
    });
  });

  group('pass (FR-20)', () {
    test('reopens the item to everyone and puts the line back to open', () async {
      seed();
      await at(later).pass(testDeal(), buyerId: 'u2');

      final store = deals.store;
      expect(store.deal('deal1').status, DealStatus.passed);
      expect(store.item('i1').status, ItemStatus.available);
      expect(store.item('i1').acceptedBuyerId, isNull);
      expect(store.request('r1').status, RequestStatus.passed);
      expect([store.request('r2').status, store.request('r2').queuePosition], [RequestStatus.open, null]);
    });

    test("after the seller's move-out, the item expires and the line closes (FR-25)", () async {
      seed();
      await at(DateTime.utc(2026, 8, 31, 22)).pass(testDeal(), buyerId: 'u2');
      expect(deals.store.item('i1').status, ItemStatus.expired);
      expect(deals.store.request('r3').status, RequestStatus.closed);
    });

    test('only the buyer passes, and only while waiting', () async {
      seed();
      await expectLater(at(later).pass(testDeal(), buyerId: 'u1'), throwsKind(AppErrorKind.permission));
      seed(status: DealStatus.sold);
      await expectLater(at(later).pass(testDeal(), buyerId: 'u2'), throwsKind(AppErrorKind.validation));
    });
  });

  group('timeOutIfOverdue (FR-20)', () {
    test('does nothing before the deadline', () async {
      seed();
      expect(await at(later).timeOutIfOverdue(testDeal(), userId: 'u1'), isFalse);
      expect(deals.transactions, 0);
    });

    test('after the deadline, either side ends it and the item reopens', () async {
      seed();
      final after = testNow.add(const Duration(hours: 24));
      expect(await at(after).timeOutIfOverdue(testDeal(), userId: 'u1'), isTrue);
      expect(deals.store.deal('deal1').status, DealStatus.timedOut);
      expect(deals.store.request('r1').status, RequestStatus.timedOut);
      expect(deals.store.item('i1').status, ItemStatus.available);

      await expectLater(at(after).timeOutIfOverdue(testDeal(), userId: 'u9'), throwsKind(AppErrorKind.permission));
    });
  });

  group('cancel (FR-42)', () {
    test('the seller cancels before confirmation: recorded, item reopened, line open', () async {
      seed();
      final c = await at(later).cancel(testDeal(), userId: 'u1', reason: ' Changed my mind ');

      expect([c.cancelledByRole, c.stage, c.reason, c.itemReopened],
          [OfferParty.seller, CancellationStage.beforeConfirmation, 'Changed my mind', true]);
      expect(deals.store.cancellations, hasLength(1));
      expect(deals.store.deal('deal1').status, DealStatus.cancelled);
      expect(deals.store.request('r1').status, RequestStatus.cancelled);
      expect(deals.store.item('i1').status, ItemStatus.available);
      expect(deals.store.request('r2').status, RequestStatus.open);
    });

    test('the buyer cancels after it was sold; after move-out the item expires', () async {
      seed(status: DealStatus.sold, itemStatus: ItemStatus.sold);
      final c = await at(DateTime.utc(2026, 9, 1)).cancel(testDeal(status: DealStatus.sold), userId: 'u2');
      expect([c.cancelledByRole, c.stage, c.itemReopened], [OfferParty.buyer, CancellationStage.afterSold, false]);
      expect(deals.store.item('i1').status, ItemStatus.expired);
    });

    test('is refused for others, ended deals, or a long reason', () async {
      seed();
      await expectLater(at(later).cancel(testDeal(), userId: 'u9'), throwsKind(AppErrorKind.permission));
      await expectLater(at(later).cancel(testDeal(), userId: 'u1', reason: 'x' * 201), throwsKind(AppErrorKind.validation));
      seed(status: DealStatus.passed);
      await expectLater(at(later).cancel(testDeal(), userId: 'u1'), throwsKind(AppErrorKind.validation));
      expect(deals.store.cancellations, isEmpty);
    });
  });

  test('a missing deal is reported plainly', () async {
    await expectLater(at(later).pass(testDeal(), buyerId: 'u2'), throwsKind(AppErrorKind.notFound));
  });

  test('watch streams come from the repository', () async {
    seed();
    final service = at(later);
    expect((await service.watchDeal('deal1').first)?.id, 'deal1');
    expect(await service.watchBuying('u2').first, hasLength(1));
    expect(await service.watchSelling('u1').first, hasLength(1));
  });
}
