// Model: Deal, DealStatus. Accepted request through confirmation, pass, timeout, sold, and completion (FR-18 to FR-21).

import '../../core/constants/app_constants.dart';
import 'advance.dart';
import 'balance_payment.dart';
import 'cancellation.dart';
import 'offer.dart';

/// Where a deal is, from acceptance to completion.
enum DealStatus {
  /// Accepted; the buyer has until [Deal.confirmBy] to confirm or pass (FR-20).
  awaitingConfirmation,
  /// The buyer says the advance is sent; the seller checks (FR-21).
  advancePending,
  /// The advance was confirmed, or not needed. The item is the buyer's.
  sold,
  /// The buyer checked the item on move-in day (FR-26).
  checked,
  /// The balance is settled (FR-28).
  completed,
  /// The buyer passed on the item (FR-20).
  passed,
  /// The window ended without an answer (FR-20).
  timedOut,
  /// The buyer or the seller cancelled it (FR-42).
  cancelled;

  /// The status stored as [name], or [awaitingConfirmation] if it is missing or unknown.
  static DealStatus fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => awaitingConfirmation);
}

/// One accepted request, from acceptance to completion (FR-18 to FR-21).
/// Stored in `deals/{id}`. Only the seller and that buyer can read it.
///
/// [queuedRequestIds] are the other requests waiting in line (FR-19). They are
/// kept here because a buyer can't read other buyers' requests, but still has
/// to put them back in play when they pass or confirm (FR-20).
///
/// [itemTitle], [itemPhotoUrl], [sellerName], [buyerName], and
/// [sellerUnitLabel] are copied in so the deal screens and My items need no
/// extra reads.
class Deal {
  /// Creates a deal for an accepted request.
  Deal({
    required this.id,
    required this.itemId,
    required this.requestId,
    required this.sellerId,
    required this.buyerId,
    required this.sellerHandoffId,
    required this.buyerHandoffId,
    required this.isSameUnit,
    required this.agreedPriceCents,
    required this.advance,
    required this.createdAt,
    required this.confirmBy,
    this.windowEndsAtMoveOut = false,
    List<String> queuedRequestIds = const [],
    this.itemTitle = '',
    this.itemPhotoUrl,
    this.sellerName = '',
    this.buyerName = '',
    this.sellerUnitLabel = '',
    this.status = DealStatus.awaitingConfirmation,
    this.confirmedAt,
    this.soldAt,
    this.checkedAt,
    this.completedAt,
    this.endedAt,
    this.windowWarningSentAt,
  }) : queuedRequestIds = List.of(queuedRequestIds);

  /// The end of the confirmation window: 24 hours after acceptance, or the
  /// seller's move-out if that comes first (FR-20).
  static DateTime confirmDeadline(DateTime acceptedAt, DateTime sellerMoveOut) {
    final full = acceptedAt.add(AppConstants.confirmationWindow);
    return sellerMoveOut.isBefore(full) ? sellerMoveOut : full;
  }

  /// The deal's document id.
  final String id;
  /// The id of the item being sold.
  final String itemId;
  /// The id of the accepted request.
  final String requestId;
  /// The seller's user id.
  final String sellerId;
  /// The buyer's user id.
  final String buyerId;
  /// The id of the seller's moving-out handoff.
  final String sellerHandoffId;
  /// The id of the buyer's moving-in handoff.
  final String buyerHandoffId;
  /// The buyer is moving into the seller's own unit, so the item stays in place.
  final bool isSameUnit;
  /// The price both sides agreed on, in cents.
  final int agreedPriceCents;
  /// The payment the seller asks for up front (FR-21).
  final Advance advance;
  /// Where the deal is now.
  DealStatus status;
  /// When the seller accepted the request.
  final DateTime createdAt;
  /// The end of the confirmation window; see [confirmDeadline] (FR-20).
  final DateTime confirmBy;

  /// True when [confirmBy] is the seller's move-out, so the item expires instead of reopening (FR-20).
  final bool windowEndsAtMoveOut;
  /// The other requests waiting in line (FR-19).
  final List<String> queuedRequestIds;
  /// The item's title.
  final String itemTitle;
  /// The item's cover photo, or null if it has none.
  final String? itemPhotoUrl;
  /// The seller's name, as the buyer sees it.
  final String sellerName;
  /// The buyer's name, as the seller sees it.
  final String buyerName;

  /// The seller's unit, for "From Leo M., Unit 1" on the buyer's list (FR-23).
  final String sellerUnitLabel;
  /// When the buyer confirmed: sent the advance, or confirmed a $0 one.
  DateTime? confirmedAt;
  /// When the deal became sold.
  DateTime? soldAt;
  /// When the buyer checked the item on move-in day.
  DateTime? checkedAt;
  /// When the balance was settled and the deal completed.
  DateTime? completedAt;

  /// When it passed, timed out, or was cancelled.
  DateTime? endedAt;

  /// When the scheduled job warned the buyer the deadline is near (FR-20).
  /// Kept here so the app's writes don't erase it.
  DateTime? windowWarningSentAt;

  /// Paid at move-in: the agreed price minus the advance.
  int balanceCents() => agreedPriceCents - advance.amountCents();

  /// The buyer hasn't confirmed or passed yet.
  bool get isAwaitingConfirmation => status == DealStatus.awaitingConfirmation;

  /// The buyer can still confirm or pass at [now].
  bool isWindowOpen(DateTime now) => isAwaitingConfirmation && now.isBefore(confirmBy);

  /// The window ended without an answer; the deal should time out (FR-20).
  bool isOverdue(DateTime now) => isAwaitingConfirmation && !now.isBefore(confirmBy);

  /// Not passed, timed out, or cancelled.
  bool get isLive => const {
        DealStatus.awaitingConfirmation,
        DealStatus.advancePending,
        DealStatus.sold,
        DealStatus.checked,
      }.contains(status);

  /// Either side can cancel any time before the handoff is complete (FR-42).
  bool canCancel() => isLive;

  /// The buyer confirms a $0 advance: sold right away (FR-20, FR-21).
  void confirmByBuyer(DateTime now) {
    if (!isWindowOpen(now) || !advance.isZero()) throw StateError('Cannot confirm this deal');
    advance.markNotNeeded(now);
    confirmedAt = now;
    markSold(now);
  }

  /// The item is now the buyer's (FR-21).
  void markSold(DateTime now) {
    status = DealStatus.sold;
    soldAt = now;
  }

  /// The buyer says the advance is sent, before the deadline (FR-20, FR-21).
  void markAdvanceSent(PaymentMethod method, DateTime now) {
    if (!isWindowOpen(now) || advance.isZero()) throw StateError('Cannot send an advance on this deal');
    advance.markSent(method, now);
    status = DealStatus.advancePending;
    confirmedAt = now;
  }

  /// After "Not received", the buyer checks and sends again.
  void resendAdvance(PaymentMethod method, DateTime now) {
    if (!needsResend) throw StateError('The advance was not marked as not received');
    advance.markSent(method, now);
  }

  /// The seller got the advance: sold (FR-21).
  void confirmAdvance(DateTime now) {
    if (!awaitingSellerCheck) throw StateError('No advance to confirm');
    advance.confirmReceived(now);
    markSold(now);
  }

  /// The seller didn't find the payment.
  void advanceNotReceived(DateTime now) {
    if (!awaitingSellerCheck) throw StateError('No advance to check');
    advance.markNotReceived(now);
  }

  /// The buyer checked it on move-in day (FR-26).
  void markChecked(DateTime now) {
    if (status != DealStatus.sold) throw StateError('Only a sold deal is checked');
    status = DealStatus.checked;
    checkedAt = now;
  }

  /// The balance is settled: paid and confirmed, or nothing to pay (FR-28).
  void complete(DateTime now) {
    if (status != DealStatus.sold && status != DealStatus.checked) throw StateError('Cannot complete a ${status.name} deal');
    status = DealStatus.completed;
    completedAt = now;
  }

  /// The buyer says they paid; the seller should check (FR-21).
  bool get awaitingSellerCheck => status == DealStatus.advancePending && advance.status == AdvanceStatus.sent;

  /// The seller said it didn't arrive; the buyer should check and send again.
  bool get needsResend => status == DealStatus.advancePending && advance.status == AdvanceStatus.notReceived;

  /// The buyer passed on the item (FR-20).
  void pass(DateTime now) => _end(DealStatus.passed, now);

  /// The window ended without an answer (FR-20).
  void timeOut(DateTime now) => _end(DealStatus.timedOut, now);

  /// Ends the deal and returns the record to save (FR-42).
  Cancellation cancel({
    required String userId,
    required String? reason,
    required bool itemReopened,
    required DateTime now,
  }) {
    if (!canCancel()) throw StateError('Cannot cancel a ${status.name} deal');
    final stage = switch (status) {
      DealStatus.awaitingConfirmation => CancellationStage.beforeConfirmation,
      DealStatus.advancePending => CancellationStage.advancePending,
      DealStatus.checked => CancellationStage.afterMoveInCheck,
      _ => CancellationStage.afterSold,
    };
    _end(DealStatus.cancelled, now);
    return Cancellation(
      id: '',
      dealId: id,
      itemId: itemId,
      cancelledBy: userId,
      cancelledByRole: userId == sellerId ? OfferParty.seller : OfferParty.buyer,
      stage: stage,
      reason: reason,
      itemReopened: itemReopened,
      createdAt: now,
    );
  }

  /// The other person in the deal.
  String otherParty(String userId) => userId == sellerId ? buyerId : sellerId;

  void _end(DealStatus status, DateTime now) {
    this.status = status;
    endedAt = now;
  }

  /// The Firestore fields for this deal.
  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'requestId': requestId,
        'sellerId': sellerId,
        'buyerId': buyerId,
        'sellerHandoffId': sellerHandoffId,
        'buyerHandoffId': buyerHandoffId,
        'isSameUnit': isSameUnit,
        'agreedPriceCents': agreedPriceCents,
        'advance': advance.toMap(),
        'status': status.name,
        'createdAt': createdAt,
        'confirmBy': confirmBy,
        'windowEndsAtMoveOut': windowEndsAtMoveOut,
        'queuedRequestIds': queuedRequestIds,
        'itemTitle': itemTitle,
        'itemPhotoUrl': itemPhotoUrl,
        'sellerName': sellerName,
        'buyerName': buyerName,
        'sellerUnitLabel': sellerUnitLabel,
        'confirmedAt': confirmedAt,
        'soldAt': soldAt,
        'checkedAt': checkedAt,
        'completedAt': completedAt,
        'endedAt': endedAt,
        'windowWarningSentAt': windowWarningSentAt,
      };

  /// Reads a deal stored under [id].
  factory Deal.fromMap(String id, Map<String, dynamic> data) {
    DateTime? date(String key) => (data[key] as DateTime?)?.toUtc();
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final advance = data['advance'];
    return Deal(
      id: id,
      itemId: data['itemId'] as String? ?? '',
      requestId: data['requestId'] as String? ?? '',
      sellerId: data['sellerId'] as String? ?? '',
      buyerId: data['buyerId'] as String? ?? '',
      sellerHandoffId: data['sellerHandoffId'] as String? ?? '',
      buyerHandoffId: data['buyerHandoffId'] as String? ?? '',
      isSameUnit: data['isSameUnit'] as bool? ?? false,
      agreedPriceCents: (data['agreedPriceCents'] as num?)?.toInt() ?? 0,
      advance: advance is Map ? Advance.fromMap(Map<String, dynamic>.from(advance)) : Advance(requestedCents: 0),
      status: DealStatus.fromName(data['status'] as String?),
      createdAt: date('createdAt') ?? epoch,
      confirmBy: date('confirmBy') ?? epoch,
      windowEndsAtMoveOut: data['windowEndsAtMoveOut'] as bool? ?? false,
      queuedRequestIds: (data['queuedRequestIds'] as List?)?.whereType<String>().toList() ?? const [],
      itemTitle: data['itemTitle'] as String? ?? '',
      itemPhotoUrl: data['itemPhotoUrl'] as String?,
      sellerName: data['sellerName'] as String? ?? '',
      buyerName: data['buyerName'] as String? ?? '',
      sellerUnitLabel: data['sellerUnitLabel'] as String? ?? '',
      confirmedAt: date('confirmedAt'),
      soldAt: date('soldAt'),
      checkedAt: date('checkedAt'),
      completedAt: date('completedAt'),
      endedAt: date('endedAt'),
      windowWarningSentAt: date('windowWarningSentAt'),
    );
  }
}
