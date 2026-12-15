import '../core/errors/app_exception.dart';
import '../core/utils/money_utils.dart';
import '../data/models/advance.dart';
import '../data/models/deal.dart';
import '../data/models/handoff.dart';
import '../data/models/item.dart';
import '../data/models/offer.dart';
import '../data/models/request.dart';
import '../data/repositories/deal_repository.dart';
import '../data/repositories/handoff_repository.dart';
import '../data/repositories/request_repository.dart';

/// Requests from "Buy" or "Offer a price" through acceptance (US-5, US-6,
/// FR-15 to FR-19). Ending a deal (pass, timeout, cancel) is in DealService.
///
/// Alerts for new requests, counters, and acceptance are sent once
/// NotificationService exists (FR-30, Sprint 4).
class RequestService {
  /// Creates the service with its repositories. [clock] sets the current time in tests.
  RequestService({
    required this._requests,
    required this._deals,
    required this._handoffs,
    DateTime Function()? clock,
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final RequestRepository _requests;
  final DealRepository _deals;
  final HandoffRepository _handoffs;
  final DateTime Function() _now;

  /// The current time in UTC, from the service's clock.
  DateTime now() => _now();

  /// "Buy for $40" or "Offer a price" (FR-15). The buyer must be moving into
  /// the item's address. A request has no timer: it stays open until the item
  /// is sold or expires, or the buyer withdraws it.
  Future<Request> sendRequest({
    required Item item,
    required String buyerId,
    required String buyerName,
    required RequestType type,
    int? offerCents,
    String? message,
  }) async {
    final now = _now();
    if (item.sellerId == buyerId) {
      throw const AppException("You can't request your own item.", kind: AppErrorKind.validation);
    }
    if (!item.isAvailable() || item.isExpired(now)) {
      throw const AppException('This item is no longer available.', kind: AppErrorKind.validation);
    }
    final int amount;
    if (type == RequestType.buy) {
      amount = item.isFree ? 0 : item.priceCents ?? 0;
    } else {
      if (item.isFree) throw const AppException('This item is free. Ask for it instead.', kind: AppErrorKind.validation);
      amount = _checkAmount(offerCents);
    }
    final note = _checkMessage(message);

    final handoff = await _handoffs.findActiveAtAddress(buyerId, item.addressId, HandoffRole.movingIn);
    if (handoff == null) {
      throw const AppException('Add the address you are moving into before sending a request.',
          kind: AppErrorKind.validation);
    }
    if (await _requests.findActiveForBuyer(item.id, buyerId) != null) {
      throw const AppException('You already have a request for this item.', kind: AppErrorKind.validation);
    }

    final request = Request(
      id: '',
      itemId: item.id,
      sellerId: item.sellerId,
      buyerId: buyerId,
      buyerHandoffId: handoff.id,
      buyerUnitId: handoff.unitId,
      buyerName: buyerName,
      buyerUnitLabel: handoff.unitLabel,
      buyerMoveDate: handoff.moveDate,
      itemTitle: item.title,
      itemPhotoUrl: item.coverUrl,
      isSameUnit: handoff.unitId == item.unitId,
      type: type,
      offers: [Offer(from: OfferParty.buyer, amountCents: amount, message: note, createdAt: now)],
      createdAt: now,
    );
    final id = await _requests.create(request);
    return Request.fromMap(id, request.toMap());
  }

  /// The buyer takes their request back before it is accepted. A request in
  /// line also leaves the line.
  Future<void> withdraw(Request request, {required String buyerId}) async {
    _checkBuyer(request, buyerId);
    if (!request.canWithdraw) {
      throw const AppException("This request can't be withdrawn now.", kind: AppErrorKind.validation);
    }
    final now = _now();
    await _deals.runTransaction((tx) async {
      final fresh = await tx.request(request.id) ?? request;
      final dealId = fresh.status == RequestStatus.queued ? fresh.dealId : null;
      fresh.withdraw(now);
      tx.saveRequest(fresh);
      if (dealId != null) tx.removeFromQueue(dealId, fresh.id);
    });
  }

  /// The seller proposes a different price (FR-16).
  Future<void> counter(Request request, {required String sellerId, required int amountCents, String? message}) async {
    _checkSeller(request, sellerId);
    if (!request.isPending) throw const AppException('This request is no longer open.', kind: AppErrorKind.validation);
    request.counter(_checkAmount(amountCents), _checkMessage(message), _now());
    await _requests.update(request);
  }

  /// The buyer takes the seller's counter price.
  Future<void> acceptCounter(Request request, {required String buyerId}) async {
    _checkBuyer(request, buyerId);
    _checkCountered(request);
    request.acceptCounter(_now());
    await _requests.update(request);
  }

  /// The buyer answers a counter with a new price.
  Future<void> reoffer(Request request, {required String buyerId, required int amountCents, String? message}) async {
    _checkBuyer(request, buyerId);
    _checkCountered(request);
    request.reoffer(_checkAmount(amountCents), _checkMessage(message), _now());
    await _requests.update(request);
  }

  /// The seller accepts one request and sets the advance (FR-18, FR-21). In
  /// one transaction: a Deal is created with the confirmation deadline (FR-20),
  /// the item is hidden from everyone else, and every other open request waits
  /// in line, first come first served (FR-19).
  Future<Deal> accept(
    Request request, {
    required String sellerId,
    required String sellerName,
    required int advanceCents,
  }) async {
    _checkSeller(request, sellerId);
    final others = (await _requests.findForItem(request.itemId, sellerId: sellerId))
        .where((r) => r.id != request.id && r.isPending)
        .toList();
    final now = _now();

    return _deals.runTransaction((tx) async {
      final item = await tx.item(request.itemId);
      final accepted = await tx.request(request.id);
      final line = <Request>[];
      for (final r in others) {
        final fresh = await tx.request(r.id);
        if (fresh != null && fresh.isPending) line.add(fresh);
      }

      if (item == null || item.sellerId != sellerId || !item.isAvailable()) {
        throw const AppException('This item is no longer available.', kind: AppErrorKind.validation);
      }
      if (item.isExpired(now)) {
        throw const AppException('Your move-out time has passed, so this item has expired.',
            kind: AppErrorKind.validation);
      }
      if (accepted == null || accepted.status != RequestStatus.open) {
        throw AppException(
          accepted?.status == RequestStatus.countered
              ? 'Wait for the buyer to answer your counter.'
              : 'This request is no longer open.',
          kind: AppErrorKind.validation,
        );
      }
      final price = accepted.currentAmountCents();
      if (advanceCents < 0 || advanceCents > price) {
        throw AppException('The advance can be from \$0 to ${MoneyUtils.format(price)}.',
            kind: AppErrorKind.validation);
      }

      final confirmBy = Deal.confirmDeadline(now, item.expiresAt);
      final deal = Deal(
        id: _deals.newId(),
        itemId: item.id,
        requestId: accepted.id,
        sellerId: sellerId,
        buyerId: accepted.buyerId,
        sellerHandoffId: item.sellerHandoffId,
        buyerHandoffId: accepted.buyerHandoffId,
        isSameUnit: accepted.isSameUnit,
        agreedPriceCents: price,
        advance: Advance(requestedCents: advanceCents),
        createdAt: now,
        confirmBy: confirmBy,
        windowEndsAtMoveOut: confirmBy.isAtSameMomentAs(item.expiresAt),
        queuedRequestIds: [for (final r in line) r.id],
        itemTitle: item.title,
        itemPhotoUrl: item.coverUrl,
        sellerName: sellerName,
        buyerName: accepted.buyerName,
        sellerUnitLabel: item.unitLabel,
      );

      accepted.accept(dealId: deal.id, confirmBy: confirmBy, now: now);
      for (final (i, r) in line.indexed) {
        r.queue(i + 1, deal.id, now);
        tx.saveRequest(r);
      }
      item.markAccepted(requestId: accepted.id, buyerId: accepted.buyerId, dealId: deal.id, now: now);
      tx
        ..saveDeal(deal)
        ..saveRequest(accepted)
        ..saveItem(item);
      return deal;
    });
  }

  /// Every request on one of the seller's items (FR-16).
  Stream<List<Request>> watchForItem(String itemId, {required String sellerId}) =>
      _requests.watchForItem(itemId, sellerId: sellerId);

  /// Every request on the seller's items, for request counts on My items (FR-23).
  Stream<List<Request>> watchForSeller(String sellerId) => _requests.watchForSeller(sellerId);

  /// The buyer's requests that are still in play, newest first.
  Stream<List<Request>> watchActiveForBuyer(String buyerId) =>
      _requests.watchForBuyer(buyerId).map((list) => list.where((r) => r.isActive()).toList());

  /// The buyer's live request on one item, for the item page.
  Stream<Request?> watchMine(String itemId, String buyerId) => _requests
      .watchForBuyer(buyerId)
      .map((list) => list.where((r) => r.itemId == itemId && r.isActive()).firstOrNull);

  /// The requests waiting in line, next first (FR-19).
  static List<Request> nextInLine(Iterable<Request> requests) =>
      requests.where((r) => r.status == RequestStatus.queued).toList()
        ..sort((a, b) => (a.queuePosition ?? 0).compareTo(b.queuePosition ?? 0));

  static int _checkAmount(int? cents) {
    if (cents == null || cents < 0 || cents > MoneyUtils.maxPriceCents) {
      throw const AppException('Enter an amount from \$0 to \$10,000.', kind: AppErrorKind.validation);
    }
    return cents;
  }

  static String? _checkMessage(String? message) {
    final trimmed = message?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.length > Request.maxMessageLength) {
      throw const AppException('Keep the message under ${Request.maxMessageLength} characters.',
          kind: AppErrorKind.validation);
    }
    return trimmed;
  }

  static void _checkBuyer(Request request, String buyerId) {
    if (request.buyerId != buyerId) {
      throw const AppException('Only the buyer can change this request.', kind: AppErrorKind.permission);
    }
  }

  static void _checkSeller(Request request, String sellerId) {
    if (request.sellerId != sellerId) {
      throw const AppException('Only the seller can answer this request.', kind: AppErrorKind.permission);
    }
  }

  static void _checkCountered(Request request) {
    if (request.status != RequestStatus.countered) {
      throw const AppException('There is no counter to answer.', kind: AppErrorKind.validation);
    }
  }
}
