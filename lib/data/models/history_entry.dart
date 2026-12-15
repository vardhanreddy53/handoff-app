// Model: PastHandoff, HistoryEntry, HistoryOutcome, HistoryEnding. Past items bought, sold, or expired (FR-39).

import 'handoff.dart';

/// What happened to an item: bought, sold, or expired unsold.
enum HistoryOutcome { bought, sold, expired }

/// How an item's story ended.
enum HistoryEnding {
  /// The deal finished.
  completed('Completed'),
  /// The deal was cancelled after the item was sold (FR-42).
  cancelled('Cancelled'),
  /// Nobody bought it before the seller's move-out (FR-25).
  expiredUnsold('Expired'),

  /// Bought, but missing on move-in day, so the balance was taken off (FR-26).
  missing('Missing at move-in');

  const HistoryEnding(this.label);

  /// The words shown in History, for example "Completed".
  final String label;
}

/// One item in a past handoff (FR-39). A read model built from Deals, Items,
/// and balances; it isn't stored.
class HistoryEntry {
  /// Creates an entry for one item.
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

  /// The id of the handoff this item belongs to.
  final String handoffId;
  /// The id of the item.
  final String itemId;
  /// The item's title.
  final String itemTitle;
  /// The deal it was bought or sold through. Null for expired items.
  final String? dealId;
  /// Bought, sold, or expired.
  final HistoryOutcome outcome;
  /// How it ended.
  final HistoryEnding ending;

  /// The agreed price for bought and sold items, the listed price for expired ones.
  final int amountCents;

  /// When it was completed, cancelled, or expired.
  final DateTime date;

  /// The seller for bought items ("From Maya C."), the buyer for sold ones ("To Priya S.").
  final String otherPerson;

  /// The seller's unit, for bought items in another unit.
  final String unitLabel;
  /// True when a bought item stays in the buyer's own unit.
  final bool isSameUnit;

  /// Counts toward money paid or received: it finished, and wasn't missing.
  bool get settled => ending == HistoryEnding.completed;
}

/// One finished handoff with everything that happened to its items (FR-39).
class PastHandoff {
  /// Creates a past handoff with its items.
  const PastHandoff({required this.handoff, required this.entries});

  /// The handoff, completed or closed.
  final Handoff handoff;
  /// Its items, in date order.
  final List<HistoryEntry> entries;

  /// The handoff's street address.
  String get addressLabel => handoff.addressLabel;
  /// The handoff's unit, for example "Unit 2".
  String get unitLabel => handoff.unitLabel;
}

/// The totals at the top of History (wireframe 15).
class HistorySummary {
  /// Creates the totals.
  const HistorySummary({
    required this.bought,
    required this.paidCents,
    required this.sold,
    required this.receivedCents,
    required this.expired,
  });

  /// Adds up [past]. Only completed items count toward bought, sold, and money.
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

  /// Items bought and completed.
  final int bought;
  /// Cents paid for those items.
  final int paidCents;
  /// Items sold and completed.
  final int sold;
  /// Cents received for those items.
  final int receivedCents;
  /// Items that expired unsold.
  final int expired;
}
