// Model: Cancellation, CancellationStage. Either side cancels before the handoff is complete (FR-42).

import 'offer.dart';

enum CancellationStage {
  beforeConfirmation,
  advancePending,
  afterSold,
  afterMoveInCheck;

  static CancellationStage fromName(String? name) =>
      values.firstWhere((s) => s.name == name, orElse: () => beforeConfirmation);
}

/// A record of a cancelled deal (FR-42). Stored in `cancellations/{id}`. The
/// app doesn't track or refund money already paid; the students settle it (FR-22).
class Cancellation {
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

  final String id;
  final String dealId;
  final String itemId;
  final String cancelledBy;
  final OfferParty cancelledByRole;
  final CancellationStage stage;
  final String? reason;

  /// False when the seller's move-out had passed, so the item expired instead.
  final bool itemReopened;
  final DateTime createdAt;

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
