import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/advance.dart';
import 'package:handoff/data/models/balance_payment.dart';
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

  group('advance (FR-21)', () {
    Deal live() => deals.store.deal('deal1');

    test('"I\'ve sent \$10": the deal and item wait for the seller, the request is confirmed', () async {
      seed(advanceCents: 1000);
      await at(later).markAdvanceSent(testDeal(), buyerId: 'u2', method: PaymentMethod.venmo);

      expect(live().status, DealStatus.advancePending);
      expect([live().advance.status, live().advance.method], [AdvanceStatus.sent, PaymentMethod.venmo]);
      expect(deals.store.item('i1').status, ItemStatus.advancePending);
      expect(deals.store.request('r1').status, RequestStatus.confirmed);
      expect(deals.store.request('r2').status, RequestStatus.queued, reason: 'the line waits until sold');
    });

    test('is refused for a \$0 advance, after the deadline, or by the seller', () async {
      seed();
      await expectLater(at(later).markAdvanceSent(testDeal(), buyerId: 'u2', method: PaymentMethod.cash),
          throwsKind(AppErrorKind.validation));
      seed(advanceCents: 1000);
      await expectLater(
        at(testNow.add(const Duration(hours: 25))).markAdvanceSent(testDeal(), buyerId: 'u2', method: PaymentMethod.cash),
        throwsKind(AppErrorKind.validation),
      );
      await expectLater(at(later).markAdvanceSent(testDeal(), buyerId: 'u1', method: PaymentMethod.cash),
          throwsKind(AppErrorKind.permission));
    });

    test('the seller confirms: sold, and the line closes', () async {
      seed(advanceCents: 1000);
      await at(later).markAdvanceSent(testDeal(), buyerId: 'u2', method: PaymentMethod.venmo);
      await expectLater(at(later).confirmAdvance(testDeal(), sellerId: 'u2'), throwsKind(AppErrorKind.permission));

      await at(later).confirmAdvance(testDeal(), sellerId: 'u1');
      expect(live().status, DealStatus.sold);
      expect(live().advance.status, AdvanceStatus.received);
      expect(deals.store.item('i1').status, ItemStatus.sold);
      expect([deals.store.request('r2').status, deals.store.request('r3').status], [RequestStatus.closed, RequestStatus.closed]);
    });

    test('nothing to confirm before it is sent', () async {
      seed(advanceCents: 1000);
      await expectLater(at(later).confirmAdvance(testDeal(), sellerId: 'u1'), throwsKind(AppErrorKind.validation));
      await expectLater(at(later).markAdvanceNotReceived(testDeal(), sellerId: 'u1'), throwsKind(AppErrorKind.validation));
    });

    test('"Not received", then the buyer sends again even after the deadline', () async {
      seed(advanceCents: 1000);
      await at(later).markAdvanceSent(testDeal(), buyerId: 'u2', method: PaymentMethod.venmo);
      await at(later).markAdvanceNotReceived(testDeal(), sellerId: 'u1');
      expect([live().advance.status, live().advance.attempts], [AdvanceStatus.notReceived, 1]);

      await at(testNow.add(const Duration(hours: 30))).markAdvanceSent(testDeal(), buyerId: 'u2', method: PaymentMethod.zelle);
      expect([live().advance.status, live().advance.method, live().status],
          [AdvanceStatus.sent, PaymentMethod.zelle, DealStatus.advancePending]);
    });

    test('the buyer asks for a different amount; the seller changes or keeps it', () async {
      seed(advanceCents: 1000);
      await at(later).requestAdvanceChange(testDeal(), buyerId: 'u2', amountCents: 500, note: '  Short on cash ');
      expect([live().advance.changeRequestedCents, live().advance.changeRequestNote], [500, 'Short on cash']);

      await at(later).declineAdvanceChange(testDeal(), sellerId: 'u1');
      expect([live().advance.requestedCents, live().advance.hasChangeRequest], [1000, false]);

      await at(later).requestAdvanceChange(testDeal(), buyerId: 'u2', amountCents: 500);
      await at(later).updateAdvance(testDeal(), sellerId: 'u1', amountCents: 500);
      expect([live().advance.requestedCents, live().advance.hasChangeRequest], [500, false]);
    });

    test('change rules: right person, a new amount within the price, before the deadline', () async {
      seed(advanceCents: 1000);
      final service = at(later);
      await expectLater(service.requestAdvanceChange(testDeal(), buyerId: 'u1', amountCents: 500), throwsKind(AppErrorKind.permission));
      await expectLater(service.requestAdvanceChange(testDeal(), buyerId: 'u2', amountCents: 1000), throwsKind(AppErrorKind.validation));
      await expectLater(service.requestAdvanceChange(testDeal(), buyerId: 'u2', amountCents: 4001), throwsKind(AppErrorKind.validation));
      await expectLater(
        service.requestAdvanceChange(testDeal(), buyerId: 'u2', amountCents: 500, note: 'x' * 201),
        throwsKind(AppErrorKind.validation),
      );
      await expectLater(service.updateAdvance(testDeal(), sellerId: 'u2', amountCents: 0), throwsKind(AppErrorKind.permission));
      await expectLater(
        at(testNow.add(const Duration(hours: 25))).updateAdvance(testDeal(), sellerId: 'u1', amountCents: 0),
        throwsKind(AppErrorKind.validation),
      );
      expect(live().advance.requestedCents, 1000);
    });
  });
}
