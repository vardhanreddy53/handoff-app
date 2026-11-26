import '../core/errors/app_exception.dart';
import '../data/models/cancellation.dart';
import '../data/models/deal.dart';
import '../data/models/item.dart';
import '../data/models/request.dart';
import '../data/repositories/deal_repository.dart';

/// What happens after the seller accepts: the buyer confirms a $0 advance or
/// passes, the window times out, or either side cancels (FR-20, FR-21, FR-42).
///
/// When a deal ends, the item reopens to everyone at the address and the
/// requests in line become open again, unless the seller's move-out has
/// passed, in which case the item expires and they close (FR-20, FR-25).
/// Nothing is accepted automatically: the seller picks again.
///
/// Sending, confirming, and changing a non-zero advance come with the advance
/// screens (Sprint 4). A scheduled function will also time out deals nobody
/// opens (Sprint 4); until then the app times them out when either side looks.
class DealService {
  DealService({required this._deals, DateTime Function()? clock}) : _now = clock ?? (() => DateTime.now().toUtc());

  final DealRepository _deals;
  final DateTime Function() _now;

  DateTime now() => _now();

  Stream<Deal?> watchDeal(String dealId) => _deals.watchById(dealId);

  Stream<List<Deal>> watchBuying(String buyerId) => _deals.watchForBuyer(buyerId);

  Stream<List<Deal>> watchSelling(String sellerId) => _deals.watchForSeller(sellerId);

  /// The buyer confirms a $0 advance: the item is sold to them at once, and
  /// the requests in line close (FR-20, FR-21).
  Future<void> confirmZeroAdvance(Deal deal, {required String buyerId}) async {
    final now = _now();
    await _deals.runTransaction((tx) async {
      final (d, item, request) = await _load(tx, deal);
      if (d.buyerId != buyerId) throw _notYours;
      if (!d.advance.isZero()) {
        throw const AppException('This deal has an advance to send first.', kind: AppErrorKind.validation);
      }
      _checkWindowOpen(d, now);
      d.confirmByBuyer(now);
      item.markSold(now);
      request.confirm(now);
      for (final id in d.queuedRequestIds) {
        tx.setQueuedStatus(id, RequestStatus.closed, now);
      }
      d.queuedRequestIds.clear();
      _save(tx, d, item, request);
    });
  }

  /// "Pass on this item" (FR-20). No penalty.
  Future<void> pass(Deal deal, {required String buyerId}) async {
    final now = _now();
    await _deals.runTransaction((tx) async {
      final (d, item, request) = await _load(tx, deal);
      if (d.buyerId != buyerId) throw _notYours;
      if (!d.isAwaitingConfirmation) {
        throw const AppException('This deal is past the confirmation step.', kind: AppErrorKind.validation);
      }
      d.pass(now);
      request.pass(now);
      _release(tx, d, item, now);
      _save(tx, d, item, request);
    });
  }

  /// Ends the deal if the buyer didn't confirm in time (FR-20). Returns true if it did.
  Future<bool> timeOutIfOverdue(Deal deal, {required String userId}) async {
    final now = _now();
    if (!deal.isOverdue(now)) return false;
    return _deals.runTransaction((tx) async {
      final (d, item, request) = await _load(tx, deal);
      if (d.buyerId != userId && d.sellerId != userId) throw _notYours;
      if (!d.isOverdue(now)) return false;
      d.timeOut(now);
      request.timeOut(now);
      _release(tx, d, item, now);
      _save(tx, d, item, request);
      return true;
    });
  }

  /// Either side ends the deal before the handoff is complete (FR-42). The
  /// item reopens unless it has expired. Money already paid is settled
  /// between the two students; the app doesn't track or refund it (FR-22).
  Future<Cancellation> cancel(Deal deal, {required String userId, String? reason}) async {
    final note = reason?.trim();
    if (note != null && note.length > Request.maxMessageLength) {
      throw const AppException('Keep the reason under ${Request.maxMessageLength} characters.',
          kind: AppErrorKind.validation);
    }
    final now = _now();
    return _deals.runTransaction((tx) async {
      final (d, item, request) = await _load(tx, deal);
      if (d.buyerId != userId && d.sellerId != userId) throw _notYours;
      if (!d.canCancel()) {
        throw const AppException('This deal has already ended.', kind: AppErrorKind.validation);
      }
      final reopened = _release(tx, d, item, now);
      final cancellation =
          d.cancel(userId: userId, reason: (note?.isEmpty ?? true) ? null : note, itemReopened: reopened, now: now);
      request.cancel(now);
      tx.addCancellation(cancellation);
      _save(tx, d, item, request);
      return cancellation;
    });
  }

  static const AppException _notYours = AppException('Only the buyer or the seller can change this deal.',
      kind: AppErrorKind.permission);

  Future<(Deal, Item, Request)> _load(DealTransaction tx, Deal deal) async {
    final d = await tx.deal(deal.id);
    final item = await tx.item(deal.itemId);
    final request = await tx.request(deal.requestId);
    if (d == null || item == null || request == null) {
      throw const AppException('This deal no longer exists.', kind: AppErrorKind.notFound);
    }
    return (d, item, request);
  }

  static void _checkWindowOpen(Deal deal, DateTime now) {
    if (deal.isOverdue(now)) {
      throw const AppException("Time's up. The seller can now pick another request.", kind: AppErrorKind.validation);
    }
    if (!deal.isWindowOpen(now)) {
      throw const AppException('This deal is past the confirmation step.', kind: AppErrorKind.validation);
    }
  }

  /// Reopens the item and its line, or expires both after the seller's
  /// move-out. Returns true if the item reopened.
  static bool _release(DealTransaction tx, Deal deal, Item item, DateTime now) {
    final reopen = !item.isExpired(now);
    if (reopen) {
      item.reopen(now);
    } else {
      item.expire(now);
    }
    for (final id in deal.queuedRequestIds) {
      tx.setQueuedStatus(id, reopen ? RequestStatus.open : RequestStatus.closed, now);
    }
    deal.queuedRequestIds.clear();
    return reopen;
  }

  static void _save(DealTransaction tx, Deal deal, Item item, Request request) {
    tx
      ..saveDeal(deal)
      ..saveItem(item)
      ..saveRequest(request);
  }
}
