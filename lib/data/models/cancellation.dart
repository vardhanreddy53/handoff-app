// Model: Cancellation, CancellationStage. Either side cancels before the handoff is complete (FR-42).

import 'offer.dart';

/// How far the deal had gone when it was cancelled (FR-42).
enum CancellationStage {
  /// Accepted, but the buyer had not confirmed yet.
  beforeConfirmation,
  /// The buyer sent the advance; the seller had not confirmed it.
  advancePending,
  /// Sold, before the move-in check.
  afterSold,
  /// After the buyer's move-in check, before the balance was settled.
  afterMoveInCheck;

  /// The stage stored as [name]. Unknown values read as [beforeConfirmation].
  static CancellationStage fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => beforeConfirmation);
}

/// A record of a cancelled deal (FR-42). Stored in `cancellations/{id}`. The
/// app doesn't track or refund money already paid; the students settle it (FR-22).
class Cancellation {
  /// Creates a cancellation record.
  const Cancellation({
    required this.id,
    required this.dealId,
    required this.itemId,
    required this.cancelledBy,
    required this.cancelledByRole,
    required this.stage,
    required this.itemReopened,
    required this.createdAt,
    this.reason,
  });

  /// The document id in `cancellations`.
  final String id;
  /// The deal that was cancelled.
  final String dealId;
  /// The item in that deal.
  final String itemId;
  /// The user id of the person who cancelled.
  final String cancelledBy;
  /// Whether the buyer or the seller cancelled.
  final OfferParty cancelledByRole;
  /// How far the deal had gone.
  final CancellationStage stage;
  /// The reason the person gave. Null when they gave none.
  final String? reason;

  /// False when the seller's move-out had passed, so the item expired instead.
  final bool itemReopened;
  /// When the deal was cancelled, in UTC.
  final DateTime createdAt;

  /// The Firestore fields for this cancellation.
  Map<String, dynamic> toMap() => {
        'dealId': dealId,
        'itemId': itemId,
        'cancelledBy': cancelledBy,
        'cancelledByRole': cancelledByRole.name,
        'stage': stage.name,
        'reason': reason,
        'itemReopened': itemReopened,
        'createdAt': createdAt,
      };

  /// Reads a cancellation stored under [id].
  factory Cancellation.fromMap(String id, Map<String, dynamic> data) => Cancellation(
        id: id,
        dealId: data['dealId'] as String? ?? '',
        itemId: data['itemId'] as String? ?? '',
        cancelledBy: data['cancelledBy'] as String? ?? '',
        cancelledByRole: OfferParty.fromName(data['cancelledByRole'] as String?),
        stage: CancellationStage.fromName(data['stage'] as String?),
        reason: data['reason'] as String?,
        itemReopened: data['itemReopened'] as bool? ?? false,
        createdAt: (data['createdAt'] as DateTime?)?.toUtc() ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}
