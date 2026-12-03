import 'package:flutter_test/flutter_test.dart';
import 'package:handoff/core/errors/app_exception.dart';
import 'package:handoff/data/models/deal.dart';
import 'package:handoff/data/models/handoff.dart';
import 'package:handoff/data/models/item.dart';
import 'package:handoff/data/models/request.dart';
import 'package:handoff/services/handoff_service.dart';
import 'package:mockito/mockito.dart';

import '../helpers.dart';
import '../mocks.dart';

void main() {
  late MockHandoffRepository handoffs;
  late MockItemRepository items;
  late MockRequestRepository requests;
  late MockDealRepository deals;
  late MockListingService listings;
  late MockRequestService requestService;
  late HandoffService service;

  setUp(() {
    handoffs = MockHandoffRepository();
    items = MockItemRepository();
    requests = MockRequestRepository();
    deals = MockDealRepository();
    listings = MockListingService();
    requestService = MockRequestService();
    service = HandoffService(
      handoffs: handoffs,
      items: items,
      requests: requests,
      deals: deals,
      listings: listings,
      requestService: requestService,
      clock: () => testNow,
    );
  });

  Item itemUnder(String handoffId, {required String id, required ItemStatus status}) =>
      Item.fromMap(id, {...testItem(id: id, status: status).toMap(), 'sellerHandoffId': handoffId});

  Request requestUnder(String handoffId, {required String id, required RequestStatus status}) =>
      Request.fromMap(id, {...testRequest(id: id, status: status).toMap(), 'buyerHandoffId': handoffId});

  group('moving out', () {
    late Handoff moveOut;

    setUp(() => moveOut = testHandoff(id: 'h1', userId: 'u1'));

    test('takes unsold items off Browse, then closes the move', () async {
      final available = itemUnder('h1', id: 'a', status: ItemStatus.available);
      final draft = itemUnder('h1', id: 'd', status: ItemStatus.draft);
      final expired = itemUnder('h1', id: 'e', status: ItemStatus.expired);
      final otherMove = itemUnder('h-old', id: 'o', status: ItemStatus.available);
      when(items.watchForSeller('u1')).thenAnswer((_) => Stream.value([available, draft, expired, otherMove]));

      await service.delete(moveOut, userId: 'u1');

      final removed = verify(listings.removeItem(captureAny, userId: 'u1')).captured.cast<Item>();
      expect(removed.map((i) => i.id), unorderedEquals(['a', 'd']));
      final saved = verify(handoffs.update(captureAny)).captured.single as Handoff;
      expect(saved.status, HandoffStatus.closed);
      expect(saved.closedAt, testNow);
    });

    for (final status in [ItemStatus.accepted, ItemStatus.advancePending, ItemStatus.sold, ItemStatus.checked]) {
      test('is refused while an item is ${status.name}, and changes nothing', () async {
        when(items.watchForSeller('u1')).thenAnswer((_) => Stream.value([
              itemUnder('h1', id: 'a', status: ItemStatus.available),
              itemUnder('h1', id: 'b', status: status),
            ]));

        await expectLater(
          service.delete(moveOut, userId: 'u1'),
          throwsA(isA<AppException>()
              .having((e) => e.kind, 'kind', AppErrorKind.validation)
              .having((e) => e.message, 'message', contains('Finish or cancel the deal first'))),
        );
        verifyNever(listings.removeItem(any, userId: anyNamed('userId')));
        verifyNever(handoffs.update(any));
      });
    }

    test('a finished sale does not block it', () async {
      when(items.watchForSeller('u1'))
          .thenAnswer((_) => Stream.value([itemUnder('h1', id: 'c', status: ItemStatus.completed)]));

      await service.delete(moveOut, userId: 'u1');

      verifyNever(listings.removeItem(any, userId: anyNamed('userId')));
      expect((verify(handoffs.update(captureAny)).captured.single as Handoff).isActive, isFalse);
    });
  });

  group('moving in', () {
    late Handoff moveIn;

    setUp(() => moveIn = testHandoff(id: 'h-u2', userId: 'u2', role: HandoffRole.movingIn));

    test('withdraws open, countered, and queued requests, then closes the move', () async {
      when(deals.findForBuyer('u2')).thenAnswer((_) async => [testDeal(status: DealStatus.passed)]);
      when(requests.watchForBuyer('u2')).thenAnswer((_) => Stream.value([
            requestUnder('h-u2', id: 'open', status: RequestStatus.open),
            requestUnder('h-u2', id: 'countered', status: RequestStatus.countered),
            requestUnder('h-u2', id: 'queued', status: RequestStatus.queued),
            requestUnder('h-u2', id: 'passed', status: RequestStatus.passed),
            requestUnder('h-other', id: 'elsewhere', status: RequestStatus.open),
          ]));

      await service.delete(moveIn, userId: 'u2');

      final withdrawn = verify(requestService.withdraw(captureAny, buyerId: 'u2')).captured.cast<Request>();
      expect(withdrawn.map((r) => r.id), unorderedEquals(['open', 'countered', 'queued']));
      expect((verify(handoffs.update(captureAny)).captured.single as Handoff).status, HandoffStatus.closed);
    });

    for (final status in [
      DealStatus.awaitingConfirmation,
      DealStatus.advancePending,
      DealStatus.sold,
      DealStatus.checked,
    ]) {
      test('is refused while a deal is ${status.name}, and changes nothing', () async {
        when(deals.findForBuyer('u2')).thenAnswer((_) async => [testDeal(status: status)]);

        await expectLater(
          service.delete(moveIn, userId: 'u2'),
          throwsA(isA<AppException>().having((e) => e.message, 'message', contains('Finish or cancel it first'))),
        );
        verifyNever(requestService.withdraw(any, buyerId: anyNamed('buyerId')));
        verifyNever(handoffs.update(any));
      });
    }
  });

  test("refuses someone else's move", () async {
    await expectLater(
      service.delete(testHandoff(userId: 'u1'), userId: 'u2'),
      throwsA(isA<AppException>().having((e) => e.kind, 'kind', AppErrorKind.permission)),
    );
    verifyNever(handoffs.update(any));
  });

  test('does nothing for a move that is already closed', () async {
    final closed = testHandoff()..close(testNow);

    await service.delete(closed, userId: 'u1');

    verifyNever(items.watchForSeller(any));
    verifyNever(handoffs.update(any));
  });
}
