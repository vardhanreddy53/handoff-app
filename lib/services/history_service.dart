import '../data/models/deal.dart';
import '../data/models/handoff.dart';
import '../data/models/history_entry.dart';
import '../data/models/item.dart';
import '../data/repositories/history_repository.dart';

/// History (FR-39): every finished handoff, with each item bought, sold, or
/// expired, its amount, its date, and how it ended. Built from Deals, Items,
/// and balances; nothing extra is stored.
class HistoryService {
  /// Creates the service with the history repository.
  HistoryService({required this._history});

  final HistoryRepository _history;

  /// Finished handoffs, the most recent move first.
  Future<List<PastHandoff>> listPastHandoffs(String userId) async => build(await _history.load(userId));

  /// Turns the raw records into History. Kept separate so it's easy to test.
  static List<PastHandoff> build(HistorySource source) {
    final missing = <String>{
      for (final p in source.payments)
        for (final l in p.lines)
          if (l.missing) l.dealId,
    };
    final dealsById = {for (final d in source.soldDeals) d.id: d};

    final past = [
      for (final h in source.handoffs)
        PastHandoff(
          handoff: h,
          entries: h.isMovingOut
              ? _sold(h, source.listedItems, dealsById)
              : _bought(h, source.boughtDeals, missing),
        ),
    ]..sort((a, b) => b.handoff.moveDate.compareTo(a.handoff.moveDate));
    return past;
  }

  /// Items the user bought on a move-in: completed, missing, or cancelled after it was theirs.
  static List<HistoryEntry> _bought(Handoff h, List<Deal> deals, Set<String> missing) {
    final entries = <HistoryEntry>[];
    for (final d in deals) {
      if (d.buyerHandoffId != h.id || d.soldAt == null) continue;
      final HistoryEnding ending;
      if (missing.contains(d.id)) {
        ending = HistoryEnding.missing;
      } else if (d.status == DealStatus.completed) {
        ending = HistoryEnding.completed;
      } else if (d.status == DealStatus.cancelled) {
        ending = HistoryEnding.cancelled;
      } else {
        continue;
      }
      entries.add(HistoryEntry(
        handoffId: h.id,
        itemId: d.itemId,
        itemTitle: d.itemTitle,
        dealId: d.id,
        outcome: HistoryOutcome.bought,
        ending: ending,
        amountCents: d.agreedPriceCents,
        date: d.completedAt ?? d.endedAt ?? d.soldAt!,
        otherPerson: d.sellerName,
        unitLabel: d.sellerUnitLabel,
        isSameUnit: d.isSameUnit,
      ));
    }
    return entries..sort((a, b) => a.date.compareTo(b.date));
  }

  /// Items the user listed on a move-out: sold and completed, or expired unsold.
  static List<HistoryEntry> _sold(Handoff h, List<Item> items, Map<String, Deal> deals) {
    final entries = <HistoryEntry>[];
    for (final item in items) {
      if (item.sellerHandoffId != h.id) continue;
      if (item.status == ItemStatus.expired) {
        entries.add(HistoryEntry(
          handoffId: h.id,
          itemId: item.id,
          itemTitle: item.title,
          outcome: HistoryOutcome.expired,
          ending: HistoryEnding.expiredUnsold,
          amountCents: item.isFree ? 0 : item.priceCents ?? 0,
          date: item.expiresAt,
        ));
        continue;
      }
      final deal = item.dealId == null ? null : deals[item.dealId];
      if (item.status != ItemStatus.completed || deal == null) continue;
      entries.add(HistoryEntry(
        handoffId: h.id,
        itemId: item.id,
        itemTitle: item.title,
        dealId: deal.id,
        outcome: HistoryOutcome.sold,
        ending: HistoryEnding.completed,
        amountCents: deal.agreedPriceCents,
        date: deal.completedAt ?? deal.soldAt ?? item.updatedAt,
        otherPerson: deal.buyerName,
      ));
    }
    return entries..sort((a, b) => a.date.compareTo(b.date));
  }
}
