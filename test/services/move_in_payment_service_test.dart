import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/balance_payment.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/move_in_check.dart';
import 'package:handoff/data/models/photo.dart';
import 'package:handoff/services/move_in_service.dart';
import 'package:handoff/services/payment_service.dart';
import 'package:mockito/mockito.dart';

import '../fakes.dart';
import '../helpers.dart';
import '../mocks.dart';

Matcher throwsKind(AppErrorKind kind) => throwsA(isA<AppException>().having((e) => e.kind, 'kind', kind));

void main() {
  late FakeDealRepository deals;
  late MockMoveInCheckRepository checks;
  late MockHandoffRepository handoffs;
  late MockPhotoStorage storage;
  late MoveInService moveIn;
  final later = testNow.add(const Duration(days: 12));

  /// The two sold deals and their items, in the transaction store.
  void seedBought() {
    final [bed, desk] = testBoughtDeals();
    deals.store
      ..put(deal: bed, item: testItem(id: 'i1', published: true)..status = ItemStatus.sold)
      ..put(deal: desk, item: testItem(id: 'i2', published: true)..status = ItemStatus.sold);
  }

  /// Arjun's answers: the bed is here and matches; the desk is [deskMissing] or doesn't match.
  MoveInCheck answered({bool deskMissing = true, bool bedMissing = false}) {
    final check = testCheck();
    check.entryFor('deal1')!
      ..present = !bedMissing
      ..matchesPhotos = bedMissing ? null : true;
    check.entryFor('deal2')!
      ..present = !deskMissing
      ..matchesPhotos = deskMissing ? null : false
      ..note = deskMissing ? null : 'Wobbly leg';
    return check;
  }

  setUp(() {
    deals = FakeDealRepository();
    checks = MockMoveInCheckRepository();
    handoffs = MockHandoffRepository();
    storage = MockPhotoStorage();
    moveIn = MoveInService(deals: deals, checks: checks, handoffs: handoffs, storage: storage, clock: () => later);
    when(handoffs.getById('h-u2'))
        .thenAnswer((_) async => testHandoff(id: 'h-u2', userId: 'u2', role: HandoffRole.movingIn));
    when(checks.getById('h-u2')).thenAnswer((_) async => null);
    when(checks.create(any)).thenAnswer((_) async => 'h-u2');
  });

  group('start (FR-26)', () {
    test("adds every sold deal for this move-in, and nothing else", () async {
      seedBought();
      deals.store.put(deal: Deal.fromMap('other', {...testDeal(id: 'other', status: DealStatus.sold).toMap(), 'buyerHandoffId': 'h-elsewhere'}));
      deals.store.put(deal: testDeal(id: 'waiting', status: DealStatus.advancePending));

      final check = await moveIn.start(buyerId: 'u2', buyerHandoffId: 'h-u2');

      expect(check.dealIds, ['deal1', 'deal2']);
      expect([check.status, check.addressId], [MoveInStatus.inProgress, testAddressId]);
      verify(checks.create(check)).called(1);
    });

    test('continues a check in progress, keeping its answers', () async {
      seedBought();
      final saved = MoveInCheck(id: 'h-u2', buyerId: 'u2', addressId: testAddressId, entries: [])
        ..addDeals([testBoughtDeals().first])
        ..start(testNow);
      saved.entryFor('deal1')!.present = false;
      when(checks.getById('h-u2')).thenAnswer((_) async => saved);

      final check = await moveIn.start(buyerId: 'u2', buyerHandoffId: 'h-u2');

      expect(check.entries, hasLength(2));
      expect(check.entryFor('deal1')!.present, isFalse);
      verify(checks.update(check)).called(1);
    });

    test('a deal cancelled since the check started is dropped, so confirming still works (FR-42)', () async {
      seedBought();
      final saved = answered(deskMissing: false);
      when(checks.getById('h-u2')).thenAnswer((_) async => saved);
      final [_, desk] = testBoughtDeals();
      deals.store.put(deal: Deal.fromMap(desk.id, {...desk.toMap(), 'status': DealStatus.cancelled.name}));

      final check = await moveIn.start(buyerId: 'u2', buyerHandoffId: 'h-u2');

      expect(check.dealIds, ['deal1']);
      expect(check.entryFor('deal1')!.matchesPhotos, isTrue, reason: 'answers for the rest are kept');
      final payments = await moveIn.confirm(check, buyerId: 'u2', buyerName: 'Arjun R.');
      expect(payments.single.dealIds, ['deal1']);
    });

    test('a confirmed check is returned as it is', () async {
      final done = answered()..confirm(later);
      when(checks.getById('h-u2')).thenAnswer((_) async => done);
      expect(await moveIn.start(buyerId: 'u2', buyerHandoffId: 'h-u2'), same(done));
      verifyNever(checks.update(any));
    });

    test("nothing to check yet, or someone else's move-in", () async {
      await expectLater(moveIn.start(buyerId: 'u2', buyerHandoffId: 'h-u2'), throwsKind(AppErrorKind.validation));
      await expectLater(moveIn.start(buyerId: 'u9', buyerHandoffId: 'h-u2'), throwsKind(AppErrorKind.notFound));
    });
  });

  test('saveProgress and addPhoto keep the answers and photos (NFR-10)', () async {
    when(storage.upload(any,
            folder: anyNamed('folder'), uploadedBy: anyNamed('uploadedBy'), kind: anyNamed('kind'), order: anyNamed('order')))
        .thenAnswer((_) async => testPhoto('mine'));
    final check = answered();

    await moveIn.saveProgress(check, buyerId: 'u2');
    verify(checks.update(check)).called(1);

    await moveIn.addPhoto(check, 'deal1', testLocalPhoto(), buyerId: 'u2');
    verify(storage.upload(any, folder: 'photos/$testAddressId/u2', uploadedBy: 'u2', kind: PhotoKind.moveIn, order: 0))
        .called(1);
    expect(check.entryFor('deal1')!.buyerPhotos.single.id, 'mine');

    check.entryFor('deal1')!.buyerPhotos.addAll([testPhoto('a'), testPhoto('b')]);
    await expectLater(moveIn.addPhoto(check, 'deal1', testLocalPhoto(), buyerId: 'u2'), throwsKind(AppErrorKind.validation));
    check.entryFor('deal2')!.note = 'x' * 301;
    await expectLater(moveIn.saveProgress(check, buyerId: 'u2'), throwsKind(AppErrorKind.validation));
    await expectLater(moveIn.saveProgress(check, buyerId: 'u1'), throwsKind(AppErrorKind.permission));
  });

  group('confirm (FR-26, FR-28)', () {
    test("checks the items and creates Maya's \$30 balance, with the missing desk taken off", () async {
      seedBought();
      final payments = await moveIn.confirm(answered(), buyerId: 'u2', buyerName: 'Arjun R.');

      final payment = payments.single;
      expect([payment.id, payment.amountCents, payment.status], ['h-u2_u1', 3000, PaymentStatus.due]);
      expect(payment.lines.map((l) => l.missing), [false, true]);
      final store = deals.store;
      expect(store.payment('h-u2_u1').buyerName, 'Arjun R.');
      expect(store.check('h-u2').isConfirmed, isTrue);
      expect([store.deal('deal1').status, store.deal('deal2').status], [DealStatus.checked, DealStatus.checked]);
      expect([store.item('i1').status, store.item('i2').status], [ItemStatus.checked, ItemStatus.checked]);
    });

    test('a seller with nothing left to pay is settled at once', () async {
      seedBought();
      final payments = await moveIn.confirm(answered(bedMissing: true), buyerId: 'u2', buyerName: 'A');
      expect(payments.single.status, PaymentStatus.nothingToPay);
      expect(deals.store.deal('deal1').status, DealStatus.completed);
      expect(deals.store.item('i2').status, ItemStatus.completed);
    });

    test('refused until every item is answered, after a deal changes, or twice', () async {
      seedBought();
      await expectLater(moveIn.confirm(testCheck(), buyerId: 'u2', buyerName: 'A'), throwsKind(AppErrorKind.validation));

      deals.store.put(deal: testBoughtDeals().first..cancel(userId: 'u1', reason: null, itemReopened: true, now: later));
      await expectLater(moveIn.confirm(answered(), buyerId: 'u2', buyerName: 'A'), throwsKind(AppErrorKind.validation));
      expect(deals.store.checks, isEmpty, reason: 'nothing was written');

      seedBought();
      deals.store.checks['h-u2'] = answered()..confirm(later);
      await expectLater(moveIn.confirm(answered(), buyerId: 'u2', buyerName: 'A'), throwsKind(AppErrorKind.validation));
    });
  });

  group('PaymentService (FR-28)', () {
    late PaymentService payments;

    setUp(() async {
      payments = PaymentService(deals: deals, payments: MockBalancePaymentRepository(), clock: () => later);
      seedBought();
      await moveIn.confirm(answered(deskMissing: false), buyerId: 'u2', buyerName: 'Arjun R.');
    });

    BalancePayment owed() => deals.store.payment('h-u2_u1');

    test("the buyer marks it paid; the seller confirms and the handoff's deals complete", () async {
      await payments.markPaid(owed(), buyerId: 'u2', method: PaymentMethod.venmo);
      expect([owed().status, owed().method], [PaymentStatus.markedPaid, PaymentMethod.venmo]);

      await payments.confirmReceived(owed(), sellerId: 'u1');
      expect(owed().status, PaymentStatus.confirmed);
      expect([deals.store.deal('deal1').status, deals.store.deal('deal2').status], [DealStatus.completed, DealStatus.completed]);
      expect(deals.store.item('i1').status, ItemStatus.completed);
    });

    test('only the right person, in the right order', () async {
      await expectLater(payments.markPaid(owed(), buyerId: 'u1', method: PaymentMethod.cash), throwsKind(AppErrorKind.permission));
      await expectLater(payments.confirmReceived(owed(), sellerId: 'u1'), throwsKind(AppErrorKind.validation));
      await payments.markPaid(owed(), buyerId: 'u2', method: PaymentMethod.cash);
      await expectLater(payments.markPaid(owed(), buyerId: 'u2', method: PaymentMethod.cash), throwsKind(AppErrorKind.validation));
      await expectLater(payments.confirmReceived(owed(), sellerId: 'u2'), throwsKind(AppErrorKind.permission));
    });

    test('a cancelled deal is left alone when the balance is confirmed', () async {
      deals.store.put(deal: deals.store.deal('deal2')..cancel(userId: 'u1', reason: null, itemReopened: false, now: later));
      await payments.markPaid(owed(), buyerId: 'u2', method: PaymentMethod.cash);
      await payments.confirmReceived(owed(), sellerId: 'u1');
      expect([deals.store.deal('deal1').status, deals.store.deal('deal2').status], [DealStatus.completed, DealStatus.cancelled]);
    });

    test('a missing balance is reported', () async {
      deals.store.payments.clear();
      await expectLater(
        payments.markPaid(BalancePayment.fromMap({'buyerHandoffId': 'x', 'sellerId': 'y'}), buyerId: 'u2', method: PaymentMethod.cash),
        throwsKind(AppErrorKind.notFound),
      );
    });
  });
}
