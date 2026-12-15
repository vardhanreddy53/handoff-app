import '../core/errors/app_exception.dart';
import '../core/utils/money_utils.dart';
import '../data/models/balance_payment.dart';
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
/// A non-zero advance goes: the buyer marks it sent with how they paid, then
/// the seller confirms it (sold) or says it didn't arrive (the buyer sends
/// again). Before it's sent, the buyer can ask for a different amount and the
/// seller can change it (FR-21). Handoff only records these steps (FR-22).
///
/// The `timeOutConfirmations` Cloud Function times out deals every 15 minutes
/// (functions/src/scheduler). The app also does it when either side opens an
/// overdue deal, so nobody waits for the next run.
class DealService {
  /// Creates the service with the deal repository. [clock] sets the current time in tests.
  DealService({required this._deals, DateTime Function()? clock}) : _now = clock ?? (() => DateTime.now().toUtc());

  final DealRepository _deals;
  final DateTime Function() _now;

  /// The current time in UTC, from the service's clock.
  DateTime now() => _now();

  /// Streams one deal as it changes, or null if it doesn't exist.
  Stream<Deal?> watchDeal(String dealId) => _deals.watchById(dealId);

  /// Streams the deals where [buyerId] is the buyer, newest first.
  Stream<List<Deal>> watchBuying(String buyerId) => _deals.watchForBuyer(buyerId);

  /// Streams the deals where [sellerId] is the seller, newest first.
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

  /// The buyer asks the seller for a different advance (FR-21).
  Future<void> requestAdvanceChange(Deal deal, {required String buyerId, required int amountCents, String? note}) async {
    final trimmed = note?.trim();
    if (trimmed != null && trimmed.length > Request.maxMessageLength) {
      throw const AppException('Keep the note under ${Request.maxMessageLength} characters.',
          kind: AppErrorKind.validation);
    }
    await _changeDeal(deal, (d, now) {
      if (d.buyerId != buyerId) throw _notYours;
      _checkWindowOpen(d, now);
      _checkAdvanceAmount(d, amountCents);
      if (amountCents == d.advance.requestedCents) {
        throw const AppException('That is the advance already asked for.', kind: AppErrorKind.validation);
      }
      d.advance.requestChange(amountCents, (trimmed?.isEmpty ?? true) ? null : trimmed);
    });
  }

  /// The seller sets a different advance, which answers any change request (FR-21).
  /// Setting it to $0 lets the buyer confirm and get the item at once.
  Future<void> updateAdvance(Deal deal, {required String sellerId, required int amountCents}) =>
      _changeDeal(deal, (d, now) {
        if (d.sellerId != sellerId) throw _notYours;
        _checkWindowOpen(d, now);
        _checkAdvanceAmount(d, amountCents);
        d.advance.update(amountCents, d.agreedPriceCents);
      });

  /// The seller keeps the advance they asked for.
  Future<void> declineAdvanceChange(Deal deal, {required String sellerId}) => _changeDeal(deal, (d, now) {
        if (d.sellerId != sellerId) throw _notYours;
        _checkWindowOpen(d, now);
        d.advance.declineChange();
      });

  /// "I've sent $10" with how the buyer paid, before the deadline. The item
  /// waits for the seller to check (FR-20, FR-21). After "Not received", this
  /// sends it again.
  Future<void> markAdvanceSent(Deal deal, {required String buyerId, required PaymentMethod method}) async {
    final now = _now();
    await _deals.runTransaction((tx) async {
      final (d, item, request) = await _load(tx, deal);
      if (d.buyerId != buyerId) throw _notYours;
      if (d.needsResend) {
        d.resendAdvance(method, now);
        tx.saveDeal(d);
        return;
      }
      _checkWindowOpen(d, now);
      if (d.advance.isZero()) {
        throw const AppException('No advance is needed. Confirm instead.', kind: AppErrorKind.validation);
      }
      d.markAdvanceSent(method, now);
      item.markAdvancePending(now);
      request.confirm(now);
      _save(tx, d, item, request);
    });
  }

  /// The seller got the advance: sold to this buyer, and the line closes (FR-21).
  Future<void> confirmAdvance(Deal deal, {required String sellerId}) async {
    final now = _now();
    await _deals.runTransaction((tx) async {
      final (d, item, _) = await _load(tx, deal);
      if (d.sellerId != sellerId) throw _notYours;
      if (!d.awaitingSellerCheck) {
        throw const AppException('There is no advance to confirm right now.', kind: AppErrorKind.validation);
      }
      d.confirmAdvance(now);
      item.markSold(now);
      for (final id in d.queuedRequestIds) {
        tx.setQueuedStatus(id, RequestStatus.closed, now);
      }
      d.queuedRequestIds.clear();
      tx
        ..saveDeal(d)
        ..saveItem(item);
    });
  }

  /// The seller didn't find the advance. The buyer is asked to check and send again.
  Future<void> markAdvanceNotReceived(Deal deal, {required String sellerId}) => _changeDeal(deal, (d, now) {
        if (d.sellerId != sellerId) throw _notYours;
        if (!d.awaitingSellerCheck) {
          throw const AppException('There is no advance to check right now.', kind: AppErrorKind.validation);
        }
        d.advanceNotReceived(now);
      });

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

  /// Changes only the deal, reading its latest version first.
  Future<void> _changeDeal(Deal deal, void Function(Deal d, DateTime now) change) async {
    final now = _now();
    await _deals.runTransaction((tx) async {
      final d = await tx.deal(deal.id);
      if (d == null) throw const AppException('This deal no longer exists.', kind: AppErrorKind.notFound);
      change(d, now);
      tx.saveDeal(d);
    });
  }

  static void _checkAdvanceAmount(Deal deal, int amountCents) {
    if (amountCents < 0 || amountCents > deal.agreedPriceCents) {
      throw AppException('The advance can be from \$0 to ${MoneyUtils.format(deal.agreedPriceCents)}.',
          kind: AppErrorKind.validation);
    }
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
