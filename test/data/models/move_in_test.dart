import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/move_in_check.dart';

import '../../helpers.dart';

void main() {
  final later = testNow.add(const Duration(days: 12));

  group('MoveInEntry (FR-26)', () {
    MoveInEntry entry() => MoveInEntry.forDeal(testBoughtDeals().first);

    test('is copied from the deal with nothing answered', () {
      final e = entry();
      expect([e.dealId, e.itemTitle, e.sellerName, e.originalBalanceCents], ['deal1', 'Full-size bed frame', 'Maya C.', 3000]);
      expect([e.present, e.matchesPhotos, e.isAnswered], [null, null, false]);
    });

    test('only a missing item changes the balance; a mismatch needs a note but keeps it', () {
      final missing = entry()..present = false;
      expect([missing.isMissing(), missing.isAnswered, missing.adjustedBalanceCents()], [true, true, 0]);

      final mismatch = entry()
        ..present = true
        ..matchesPhotos = false;
      expect([mismatch.isMismatch(), mismatch.isAnswered], [true, false], reason: 'needs a note');
      mismatch.note = '  Slat is cracked ';
      expect([mismatch.isAnswered, mismatch.adjustedBalanceCents()], [true, 3000]);

      final fine = entry()..present = true;
      expect(fine.isAnswered, isFalse, reason: 'matches photos not answered');
      fine.matchesPhotos = true;
      expect(fine.isAnswered, isTrue);
    });
  });

  group('MoveInCheck', () {
    test('a missing desk takes Maya from \$55 to \$30 (guide 5.13)', () {
      final check = testCheck();
      expect([check.status, check.startedAt, check.dealIds], [MoveInStatus.inProgress, testNow, ['deal1', 'deal2']]);
      expect(check.isReadyToConfirm(), isFalse);
      expect(() => check.confirm(later), throwsStateError);

      check.entryFor('deal1')!
        ..present = true
        ..matchesPhotos = true;
      check.entryFor('deal2')!.present = false;

      final [maya] = check.balancesBySeller();
      expect([maya.originalCents, maya.amountCents, maya.dealIds, maya.nothingToPay()], [5500, 3000, ['deal1', 'deal2'], false]);
      expect(check.totalDueCents(), 3000);
      expect(check.missingEntries().map((e) => e.dealId), ['deal2']);
      expect(check.answeredCount, 2);

      check.confirm(later);
      expect([check.isConfirmed, check.confirmedAt], [true, later]);
      expect(check.isReadyToConfirm(), isFalse, reason: 'already confirmed');
    });

    test('newly sold deals are added and answers are kept', () {
      final check = MoveInCheck(id: 'h-u2', buyerId: 'u2', addressId: 'a', entries: [])..addDeals([testBoughtDeals().first]);
      check.entryFor('deal1')!.present = false;
      check.addDeals(testBoughtDeals());
      expect(check.entries, hasLength(2));
      expect(check.entryFor('deal1')!.present, isFalse);
      expect(check.entryFor('nope'), isNull);
    });

    test('round-trips with entries and photos', () {
      final check = testCheck();
      check.entryFor('deal1')!
        ..present = true
        ..matchesPhotos = false
        ..note = 'Scratched'
        ..buyerPhotos.add(testPhoto('mine'));
      final copy = MoveInCheck.fromMap(check.id, check.toMap());
      expect([copy.buyerHandoffId, copy.addressId, copy.status], ['h-u2', testAddressId, MoveInStatus.inProgress]);
      final e = copy.entryFor('deal1')!;
      expect([e.present, e.matchesPhotos, e.note, e.buyerPhotos.single.id], [true, false, 'Scratched', 'mine']);
      expect(check.toMap()['dealIds'], ['deal1', 'deal2']);
      expect(MoveInStatus.fromName('nope'), MoveInStatus.notStarted);
    });
  });

  group('BalancePayment (FR-28)', () {
    MoveInCheck answered({bool deskMissing = true, bool bedMissing = false}) {
      final check = testCheck();
      check.entryFor('deal1')!
        ..present = !bedMissing
        ..matchesPhotos = bedMissing ? null : true;
      check.entryFor('deal2')!
        ..present = !deskMissing
        ..matchesPhotos = deskMissing ? null : false
        ..note = deskMissing ? null : 'Wobbly leg';
      return check..confirm(later);
    }

    test('is built from the check: lines say what was missing or did not match', () {
      final check = answered(deskMissing: false);
      final p = BalancePayment.fromCheck(check, check.balancesBySeller().single, buyerName: 'Arjun R.', now: later);
      expect([p.id, p.amountCents, p.status, p.dealIds], ['h-u2_u1', 5500, PaymentStatus.due, ['deal1', 'deal2']]);
      expect(p.lines.last.mismatch, isTrue);
      expect(p.lines.last.note, 'Wobbly leg');

      final copy = BalancePayment.fromMap(p.toMap());
      expect([copy.id, copy.buyerName, copy.lines.length, copy.lines.last.note], ['h-u2_u1', 'Arjun R.', 2, 'Wobbly leg']);
    });

    test('nothing to pay when everything from that seller is missing', () {
      final check = answered(bedMissing: true);
      final p = BalancePayment.fromCheck(check, check.balancesBySeller().single, buyerName: 'A', now: later);
      expect([p.amountCents, p.status, p.isSettled], [0, PaymentStatus.nothingToPay, true]);
      expect(() => p.markPaid(PaymentMethod.cash, later), throwsStateError);
    });

    test('marked paid, then confirmed by the seller', () {
      final check = answered();
      final p = BalancePayment.fromCheck(check, check.balancesBySeller().single, buyerName: 'A', now: later);
      expect(() => p.confirmReceived(later), throwsStateError);
      p.markPaid(PaymentMethod.zelle, later);
      expect([p.status, p.method, p.buyerMarkedPaidAt, p.isSettled], [PaymentStatus.markedPaid, PaymentMethod.zelle, later, false]);
      p.confirmReceived(later);
      expect([p.status, p.sellerConfirmedAt, p.isSettled], [PaymentStatus.confirmed, later, true]);
      expect(PaymentStatus.fromName('nope'), PaymentStatus.due);
    });
  });

  test('deals and items are checked, then completed', () {
    final deal = testDeal(status: DealStatus.sold)..markChecked(later);
    expect([deal.status, deal.checkedAt], [DealStatus.checked, later]);
    expect(() => deal.markChecked(later), throwsStateError);
    deal.complete(later);
    expect([deal.status, deal.completedAt, deal.isLive], [DealStatus.completed, later, false]);
    expect(() => testDeal().complete(later), throwsStateError);

    final item = testItem(published: true)..markChecked(later);
    expect([item.status, item.isLocked()], [ItemStatus.checked, true]);
    item.markCompleted(later);
    expect(item.status, ItemStatus.completed);
  });
}
