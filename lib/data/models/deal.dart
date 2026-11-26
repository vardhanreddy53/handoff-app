// Model: Deal, DealStatus. Accepted request through confirmation, pass, timeout, sold, and completion (FR-18 to FR-21).

import '../../core/constants/app_constants.dart';
import 'advance.dart';
import 'balance_payment.dart';
import 'cancellation.dart';
import 'offer.dart';

enum DealStatus {
  /// Accepted; the buyer has until [Deal.confirmBy] to confirm or pass (FR-20).
  awaitingConfirmation,
  advancePending,
  sold,
  checked,
  completed,
  passed,
  timedOut,
  cancelled;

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

  final String id;
  final String itemId;
  final String requestId;
  final String sellerId;
  final String buyerId;
  final String sellerHandoffId;
  final String buyerHandoffId;
  final bool isSameUnit;
  final int agreedPriceCents;
  final Advance advance;
  DealStatus status;
  final DateTime createdAt;
  final DateTime confirmBy;

  /// True when [confirmBy] is the seller's move-out, so the item expires instead of reopening (FR-20).
  final bool windowEndsAtMoveOut;
  final List<String> queuedRequestIds;
  final String itemTitle;
  final String? itemPhotoUrl;
  final String sellerName;
  final String buyerName;

  /// The seller's unit, for "From Leo M., Unit 1" on the buyer's list (FR-23).
  final String sellerUnitLabel;
  DateTime? confirmedAt;
  DateTime? soldAt;
  DateTime? checkedAt;
  DateTime? completedAt;

  /// When it passed, timed out, or was cancelled.
  DateTime? endedAt;

  /// When the scheduled job warned the buyer the deadline is near (FR-20).
  /// Kept here so the app's writes don't erase it.
  DateTime? windowWarningSentAt;

  /// Paid at move-in: the agreed price minus the advance.
  int balanceCents() => agreedPriceCents - advance.amountCents();

  bool get isAwaitingConfirmation => status == DealStatus.awaitingConfirmation;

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

  void pass(DateTime now) => _end(DealStatus.passed, now);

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
