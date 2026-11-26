import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/advance.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/browse_sort.dart';
import 'package:handoff/data/models/cancellation.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/offer.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/data/models/request_sort.dart';

import '../../helpers.dart';

void main() {
  final later = testNow.add(const Duration(hours: 1));

  group('Request (FR-15, FR-16)', () {
    test('counter, then the buyer takes the counter price', () {
      final r = testRequest(type: RequestType.offer, amountCents: 3000)..counter(3500, 'Meet me halfway?', later);
      expect(r.status, RequestStatus.countered);
      expect(r.currentAmountCents(), 3500);
      expect(r.latestOffer().from, OfferParty.seller);

      r.acceptCounter(later);
      expect(r.status, RequestStatus.open);
      expect(r.currentAmountCents(), 3500);
      expect(r.latestOffer().from, OfferParty.buyer);
      expect(r.offers, hasLength(3));
    });

    test('the buyer can answer a counter with a new price', () {
      final r = testRequest(amountCents: 3000)
        ..counter(3800, null, later)
        ..reoffer(3400, 'Last offer', later);
      expect([r.status, r.currentAmountCents(), r.message], [RequestStatus.open, 3400, null]);
      expect(() => r.reoffer(3000, null, later), throwsStateError, reason: 'only after a counter');
    });

    test('only an open request can be accepted', () {
      final countered = testRequest()..counter(5000, null, later);
      expect(() => countered.accept(dealId: 'd', confirmBy: later, now: later), throwsStateError);

      final r = testRequest()..accept(dealId: 'd', confirmBy: testNow.add(const Duration(hours: 24)), now: testNow);
      expect([r.status, r.dealId, r.acceptedAt], [RequestStatus.accepted, 'd', testNow]);
      expect(r.isConfirmWindowOpen(later), isTrue);
      expect(r.isConfirmWindowOpen(testNow.add(const Duration(hours: 24))), isFalse);
    });

    test('queue, requeue, and withdraw (FR-18, FR-19)', () {
      final r = testRequest()..queue(2, 'd', later);
      expect([r.status, r.queuePosition, r.dealId], [RequestStatus.queued, 2, 'd']);
      expect(r.canWithdraw, isTrue);

      r.requeue(later);
      expect([r.status, r.queuePosition, r.dealId], [RequestStatus.open, null, null]);

      r.withdraw(later);
      expect([r.status, r.closedAt, r.isActive()], [RequestStatus.withdrawn, later, false]);
      expect(() => r.withdraw(later), throwsStateError);
    });

    test('ending states are not active', () {
      for (final end in [
        (Request r) => r.pass(later),
        (Request r) => r.timeOut(later),
        (Request r) => r.cancel(later),
        (Request r) => r.close(later),
      ]) {
        final r = testRequest();
        end(r);
        expect(r.isActive(), isFalse);
        expect(r.closedAt, later);
      }
      expect((testRequest()..confirm(later)).isActive(), isTrue);
    });

    test('round-trips through a map', () {
      final r = testRequest(message: 'Is it sturdy?')..counter(3500, 'Sure', later);
      final copy = Request.fromMap('r1', r.toMap());
      expect(copy.offers.map((o) => o.amountCents), [4000, 3500]);
      expect(copy.message, 'Is it sturdy?');
      expect([copy.status, copy.buyerName, copy.buyerUnitLabel, copy.itemTitle, copy.isSameUnit],
          [RequestStatus.countered, 'Arjun R.', 'Unit 2', 'Full-size bed frame', true]);
      expect(copy.buyerMoveDate, DateTime.utc(2026, 9, 1, 16));
      expect(Request.fromMap('x', {}).currentAmountCents(), 0, reason: 'a missing price history still loads');
      expect(RequestType.fromName('offer'), RequestType.offer);
      expect(RequestStatus.fromName('nope'), RequestStatus.open);
    });
  });

  group('RequestSort (FR-17)', () {
    final requests = [
      testRequest(id: 'a', amountCents: 3000, unitLabel: 'Unit 10', createdAt: testNow),
      testRequest(id: 'b', amountCents: 4000, unitLabel: 'Unit 2', createdAt: later),
      testRequest(id: 'c', amountCents: 3500, unitLabel: 'Unit 3', createdAt: testNow.add(const Duration(hours: 2))),
    ];

    test('highest offer first by default', () {
      expect(RequestSort.standard.apply(requests).map((r) => r.id), ['b', 'c', 'a']);
      expect(RequestSort.standard.label, 'Highest offer');
    });

    test('newest first, and units in number order', () {
      expect(const RequestSort(RequestSortField.newest, SortOrder.descending).apply(requests).map((r) => r.id),
          ['c', 'b', 'a']);
      expect(const RequestSort(RequestSortField.unit, SortOrder.ascending).apply(requests).map((r) => r.id),
          ['b', 'c', 'a']);
      expect(RequestSort.compareUnits('Unit B', 'Unit 2'), greaterThan(0));
    });

    test('round-trips, and natural orders', () {
      const sort = RequestSort(RequestSortField.unit, SortOrder.descending);
      expect(RequestSort.fromMap(sort.toMap()), sort);
      expect(RequestSort.fromMap({'field': 'nope'}), isNull);
      expect(RequestSort.fromMap(null), isNull);
      expect(RequestSortField.amount.naturalOrder, SortOrder.descending);
      expect(RequestSortField.unit.naturalOrder, SortOrder.ascending);
    });
  });

  group('Deal (FR-20, FR-21, FR-42)', () {
    test('the window is 24 hours, or ends at the seller move-out if sooner', () {
      final moveOut = DateTime.utc(2026, 8, 31, 22);
      expect(Deal.confirmDeadline(testNow, moveOut), testNow.add(const Duration(hours: 24)));
      final lateAccept = DateTime.utc(2026, 8, 31, 10);
      expect(Deal.confirmDeadline(lateAccept, moveOut), moveOut);
    });

    test('a buyer confirming a \$0 advance makes it sold at once', () {
      final deal = testDeal()..confirmByBuyer(later);
      expect([deal.status, deal.soldAt, deal.confirmedAt], [DealStatus.sold, later, later]);
      expect(deal.advance.status, AdvanceStatus.notNeeded);
      expect(deal.balanceCents(), 4000);

      expect(() => testDeal(advanceCents: 1000).confirmByBuyer(later), throwsStateError);
      expect(() => testDeal().confirmByBuyer(testNow.add(const Duration(hours: 25))), throwsStateError);
    });

    test('overdue, live, and balance', () {
      final deal = testDeal(advanceCents: 1000);
      expect(deal.balanceCents(), 3000);
      expect(deal.isWindowOpen(later), isTrue);
      expect(deal.isOverdue(testNow.add(const Duration(hours: 24))), isTrue);
      expect((testDeal()..pass(later)).isLive, isFalse);
      expect((testDeal()..timeOut(later)).status, DealStatus.timedOut);
    });

    test('cancel records who cancelled and at which stage', () {
      final c = testDeal().cancel(userId: 'u2', reason: 'Found another', itemReopened: true, now: later);
      expect([c.cancelledByRole, c.stage, c.reason, c.itemReopened],
          [OfferParty.buyer, CancellationStage.beforeConfirmation, 'Found another', true]);

      final sold = testDeal(status: DealStatus.sold);
      expect(sold.cancel(userId: 'u1', reason: null, itemReopened: false, now: later).stage, CancellationStage.afterSold);
      expect(sold.status, DealStatus.cancelled);
      expect(() => sold.cancel(userId: 'u1', reason: null, itemReopened: false, now: later), throwsStateError);
      expect(testDeal().otherParty('u1'), 'u2');
      expect(testDeal().otherParty('u2'), 'u1');
    });

    test('round-trips with its advance and queue', () {
      final deal = testDeal(advanceCents: 1000, queued: ['r2', 'r3'])..windowWarningSentAt = later;
      final copy = Deal.fromMap(deal.id, deal.toMap());
      expect(copy.windowWarningSentAt, later, reason: "the app's writes keep the server's marker");
      expect([copy.advance.requestedCents, copy.queuedRequestIds, copy.sellerName, copy.confirmBy],
          [1000, ['r2', 'r3'], 'Maya C.', deal.confirmBy]);
      final advance = Advance.fromMap((Advance(requestedCents: 500)..markNotNeeded(later)).toMap());
      expect([advance.status, advance.confirmedAt], [AdvanceStatus.notNeeded, later]);

      final cancellation = Cancellation.fromMap(
        'c1',
        testDeal().cancel(userId: 'u1', reason: null, itemReopened: true, now: later).toMap(),
      );
      expect([cancellation.cancelledByRole, cancellation.dealId], [OfferParty.seller, 'deal1']);
    });
  });

  group('Item deal steps (FR-18, FR-20)', () {
    test('accept hides it; reopen and expire clear the deal', () {
      final item = testItem(published: true)..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'd', now: later);
      expect([item.status, item.acceptedBuyerId, item.dealId], [ItemStatus.accepted, 'u2', 'd']);
      expect([item.hasPendingDeal, item.isEditable], [true, false]);
      expect(() => item.markAccepted(requestId: 'r2', buyerId: 'u3', dealId: 'e', now: later), throwsStateError);

      final copy = Item.fromMap(item.id, item.toMap());
      expect(copy.acceptedBuyerId, 'u2');

      item.reopen(later);
      expect([item.status, item.acceptedBuyerId, item.dealId, item.acceptedRequestId],
          [ItemStatus.available, null, null, null]);

      item
        ..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'd', now: later)
        ..expire(later);
      expect([item.status, item.dealId], [ItemStatus.expired, null]);
    });
  });

  group('Advance steps (FR-21)', () {
    test('the buyer marks a non-zero advance sent before the deadline', () {
      final deal = testDeal(advanceCents: 1000)..markAdvanceSent(PaymentMethod.zelle, later);
      expect([deal.status, deal.confirmedAt], [DealStatus.advancePending, later]);
      expect([deal.advance.status, deal.advance.method, deal.advance.sentCents, deal.advance.sentAt],
          [AdvanceStatus.sent, PaymentMethod.zelle, 1000, later]);
      expect(deal.awaitingSellerCheck, isTrue);

      expect(() => testDeal().markAdvanceSent(PaymentMethod.cash, later), throwsStateError, reason: r'$0 is confirmed instead');
      expect(() => testDeal(advanceCents: 1000).markAdvanceSent(PaymentMethod.cash, testNow.add(const Duration(hours: 24))),
          throwsStateError);
    });

    test('the seller confirms it, or says it did not arrive and the buyer sends again', () {
      final deal = testDeal(advanceCents: 1000)
        ..markAdvanceSent(PaymentMethod.venmo, later)
        ..advanceNotReceived(later);
      expect([deal.needsResend, deal.advance.attempts, deal.advance.notReceivedAt], [true, 1, later]);
      expect(() => deal.confirmAdvance(later), throwsStateError);

      deal.resendAdvance(PaymentMethod.cash, later);
      expect([deal.awaitingSellerCheck, deal.advance.method], [true, PaymentMethod.cash]);

      deal.confirmAdvance(later);
      expect([deal.status, deal.advance.status, deal.soldAt], [DealStatus.sold, AdvanceStatus.received, later]);
      expect(() => deal.advanceNotReceived(later), throwsStateError);
      expect(() => testDeal(advanceCents: 1000).resendAdvance(PaymentMethod.cash, later), throwsStateError);
    });

    test('asking to change, then the seller sets or keeps the amount', () {
      final advance = Advance(requestedCents: 1000)..requestChange(500, 'Short on cash');
      expect([advance.hasChangeRequest, advance.changeRequestNote], [true, 'Short on cash']);
      advance.declineChange();
      expect([advance.hasChangeRequest, advance.requestedCents], [false, 1000]);

      advance
        ..requestChange(500, null)
        ..update(500, 4000);
      expect([advance.requestedCents, advance.hasChangeRequest], [500, false]);
      expect(() => advance.update(4001, 4000), throwsRangeError);
    });

    test('the method and seller unit round-trip', () {
      final deal = testDeal(advanceCents: 1000)..markAdvanceSent(PaymentMethod.venmo, later);
      final copy = Deal.fromMap(deal.id, {...deal.toMap(), 'sellerUnitLabel': 'Unit 1'});
      expect([copy.advance.method, copy.sellerUnitLabel], [PaymentMethod.venmo, 'Unit 1']);
      expect(PaymentMethod.fromName('nope'), isNull);
      expect(PaymentMethod.zelle.label, 'Zelle');
    });

    test('the item waits while the seller checks', () {
      final item = testItem(published: true)
        ..markAccepted(requestId: 'r1', buyerId: 'u2', dealId: 'd', now: later)
        ..markAdvancePending(later);
      expect([item.status, item.hasPendingDeal, item.isEditable], [ItemStatus.advancePending, true, false]);
    });
  });
}
