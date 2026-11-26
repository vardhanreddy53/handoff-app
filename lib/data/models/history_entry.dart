// Model: PastHandoff, HistoryEntry, HistoryOutcome, HistoryEnding. Past items bought, sold, or expired (FR-39).

import 'handoff.dart';

enum HistoryOutcome { bought, sold, expired }

/// How an item's story ended.
enum HistoryEnding {
  completed('Completed'),
  cancelled('Cancelled'),
  expiredUnsold('Expired'),

  /// Bought, but missing on move-in day, so the balance was taken off (FR-26).
  missing('Missing at move-in');

  const HistoryEnding(this.label);

  final String label;
}

/// One item in a past handoff (FR-39). A read model built from Deals, Items,
/// and balances; it isn't stored.
class HistoryEntry {
  const HistoryEntry({
    required this.handoffId,
    required this.itemId,
    required this.itemTitle,
    required this.outcome,
    required this.ending,
    required this.amountCents,
    required this.date,
    this.dealId,
    this.otherPerson = '',
    this.unitLabel = '',
    this.isSameUnit = false,
  });

  final String handoffId;
  final String itemId;
  final String itemTitle;
  final String? dealId;
  final HistoryOutcome outcome;
  final HistoryEnding ending;

  /// The agreed price for bought and sold items, the listed price for expired ones.
  final int amountCents;

  /// When it was completed, cancelled, or expired.
  final DateTime date;

  /// The seller for bought items ("From Maya C."), the buyer for sold ones ("To Priya S.").
  final String otherPerson;

  /// The seller's unit, for bought items in another unit.
  final String unitLabel;
  final bool isSameUnit;

  /// Counts toward money paid or received: it finished, and wasn't missing.
  bool get settled => ending == HistoryEnding.completed;
}

/// One finished handoff with everything that happened to its items (FR-39).
class PastHandoff {
  const PastHandoff({required this.handoff, required this.entries});

  final Handoff handoff;
  final List<HistoryEntry> entries;

  String get addressLabel => handoff.addressLabel;
  String get unitLabel => handoff.unitLabel;
}

/// The totals at the top of History (wireframe 15).
class HistorySummary {
  const HistorySummary({
    required this.bought,
    required this.paidCents,
    required this.sold,
    required this.receivedCents,
    required this.expired,
  });

  factory HistorySummary.of(Iterable<PastHandoff> past) {
    final entries = past.expand((p) => p.entries).toList();
    final bought = entries.where((e) => e.outcome == HistoryOutcome.bought && e.settled).toList();
    final sold = entries.where((e) => e.outcome == HistoryOutcome.sold && e.settled).toList();
    return HistorySummary(
      bought: bought.length,
      paidCents: bought.fold(0, (sum, e) => sum + e.amountCents),
      sold: sold.length,
      receivedCents: sold.fold(0, (sum, e) => sum + e.amountCents),
      expired: entries.where((e) => e.outcome == HistoryOutcome.expired).length,
    );
  }

  final int bought;
  final int paidCents;
  final int sold;
  final int receivedCents;
  final int expired;
}
