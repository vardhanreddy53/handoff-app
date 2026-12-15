// Model: MoveInCheck, MoveInEntry, MoveInStatus. Here / Matches photos; only missing items change the balance (FR-26).

import 'deal.dart';
import 'photo.dart';

enum MoveInStatus {
  notStarted,
  inProgress,
  confirmed;

  static MoveInStatus fromName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => notStarted);
}

/// One bought item on move-in day (FR-26). [present] and [matchesPhotos] stay
/// null until the buyer answers, so nothing counts as missing by accident.
/// The seller and item details are copied from the Deal so the check needs
/// no extra reads.
class MoveInEntry {
  MoveInEntry({
    required this.dealId,
    required this.itemId,
    required this.sellerId,
    required this.itemTitle,
    required this.originalBalanceCents,
    this.sellerName = '',
    this.sellerUnitLabel = '',
    this.isSameUnit = false,
    this.sellerPhotoUrl,
    this.present,
    this.matchesPhotos,
    this.note,
    List<Photo>? buyerPhotos,
  }) : buyerPhotos = buyerPhotos ?? [];

  /// An entry for a sold deal, with nothing answered yet.
  factory MoveInEntry.forDeal(Deal deal) => MoveInEntry(
        dealId: deal.id,
        itemId: deal.itemId,
        sellerId: deal.sellerId,
        sellerName: deal.sellerName,
        sellerUnitLabel: deal.sellerUnitLabel,
        isSameUnit: deal.isSameUnit,
        itemTitle: deal.itemTitle,
        sellerPhotoUrl: deal.itemPhotoUrl,
        originalBalanceCents: deal.balanceCents(),
      );

  static const int maxPhotos = 3;
  static const int maxNoteLength = 300;

  final String dealId;
  final String itemId;
  final String sellerId;
  final String sellerName;
  final String sellerUnitLabel;
  final bool isSameUnit;
  final String itemTitle;
  final String? sellerPhotoUrl;

  /// "Here" (true) or "Missing" (false).
  bool? present;

  /// "Matches photos" (true) or "Doesn't match" (false). Only asked when present.
  bool? matchesPhotos;

  /// What doesn't match. Needed for a mismatch.
  String? note;

  /// The buyer's own photos, next to the seller's.
  final List<Photo> buyerPhotos;

  /// The price minus the advance, before the check.
  final int originalBalanceCents;

  bool isMissing() => present == false;

  bool isMismatch() => present == true && matchesPhotos == false;

  /// Answered fully: missing, or here with a match answer and, for a mismatch, a note.
  bool get isAnswered {
    if (present == false) return true;
    if (present != true || matchesPhotos == null) return false;
    return matchesPhotos! || (note?.trim().isNotEmpty ?? false);
  }

  /// Only a missing item changes the balance, to nothing (FR-26). A mismatch
  /// keeps it; any price change is agreed outside the app.
  int adjustedBalanceCents() => isMissing() ? 0 : originalBalanceCents;

  Map<String, dynamic> toMap() => {
        'dealId': dealId,
        'itemId': itemId,
        'sellerId': sellerId,
        'sellerName': sellerName,
        'sellerUnitLabel': sellerUnitLabel,
        'isSameUnit': isSameUnit,
        'itemTitle': itemTitle,
        'sellerPhotoUrl': sellerPhotoUrl,
        'present': present,
        'matchesPhotos': matchesPhotos,
        'note': note,
        'buyerPhotos': [for (final p in buyerPhotos) p.toMap()],
        'originalBalanceCents': originalBalanceCents,
      };

  factory MoveInEntry.fromMap(Map<String, dynamic> data) => MoveInEntry(
        dealId: data['dealId'] as String? ?? '',
        itemId: data['itemId'] as String? ?? '',
        sellerId: data['sellerId'] as String? ?? '',
        sellerName: data['sellerName'] as String? ?? '',
        sellerUnitLabel: data['sellerUnitLabel'] as String? ?? '',
        isSameUnit: data['isSameUnit'] as bool? ?? false,
        itemTitle: data['itemTitle'] as String? ?? '',
        sellerPhotoUrl: data['sellerPhotoUrl'] as String?,
        present: data['present'] as bool?,
        matchesPhotos: data['matchesPhotos'] as bool?,
        note: data['note'] as String?,
        buyerPhotos: [
          for (final p in (data['buyerPhotos'] as List?) ?? const []) Photo.fromMap(Map<String, dynamic>.from(p as Map)),
        ],
        originalBalanceCents: (data['originalBalanceCents'] as num?)?.toInt() ?? 0,
      );
}

/// What the buyer owes one seller after the check (FR-26, FR-28).
class SellerBalance {
  const SellerBalance({
    required this.sellerId,
    required this.sellerName,
    required this.unitLabel,
    required this.isSameUnit,
    required this.dealIds,
    required this.amountCents,
    required this.originalCents,
  });

  final String sellerId;
  final String sellerName;
  final String unitLabel;
  final bool isSameUnit;
  final List<String> dealIds;

  /// After missing items are taken off.
  final int amountCents;

  /// Before the check.
  final int originalCents;

  bool nothingToPay() => amountCents == 0;
}

/// The buyer's move-in check for one moving-in handoff (FR-26). Stored in
/// `moveInChecks/{buyerHandoffId}`, so there is only ever one. [dealIds]
/// lists the entries' deals so security rules can check them.
class MoveInCheck {
  MoveInCheck({
    required this.id,
    required this.buyerId,
    required this.addressId,
    required List<MoveInEntry> entries,
    this.status = MoveInStatus.notStarted,
    this.startedAt,
    this.confirmedAt,
  }) : entries = List.of(entries);

  /// Same as the buyer's moving-in handoff id.
  final String id;
  final String buyerId;
  final String addressId;
  final List<MoveInEntry> entries;
  MoveInStatus status;
  DateTime? startedAt;
  DateTime? confirmedAt;

  String get buyerHandoffId => id;

  List<String> get dealIds => [for (final e in entries) e.dealId];

  bool get isConfirmed => status == MoveInStatus.confirmed;

  MoveInEntry? entryFor(String dealId) {
    for (final e in entries) {
      if (e.dealId == dealId) return e;
    }
    return null;
  }

  /// Adds entries for newly sold deals and keeps the answers already given.
  void addDeals(Iterable<Deal> deals) {
    for (final d in deals) {
      if (entryFor(d.id) == null) entries.add(MoveInEntry.forDeal(d));
    }
  }

  /// Matches the check to what the buyer owns now: adds newly sold deals and
  /// drops ones cancelled since it started (FR-42), so confirming doesn't fail
  /// on an item that is no longer theirs. Answers for the rest are kept.
  void syncDeals(Iterable<Deal> sold) {
    final ids = {for (final d in sold) d.id};
    entries.removeWhere((e) => !ids.contains(e.dealId));
    addDeals(sold);
  }

  int get answeredCount => entries.where((e) => e.isAnswered).length;

  bool isReadyToConfirm() => !isConfirmed && entries.isNotEmpty && entries.every((e) => e.isAnswered);

  void start(DateTime now) {
    if (status == MoveInStatus.notStarted) {
      status = MoveInStatus.inProgress;
      startedAt = now;
    }
  }

  void confirm(DateTime now) {
    if (!isReadyToConfirm()) throw StateError('Every item needs an answer first');
    status = MoveInStatus.confirmed;
    confirmedAt = now;
  }

  List<MoveInEntry> missingEntries() => entries.where((e) => e.isMissing()).toList();

  List<MoveInEntry> mismatchedEntries() => entries.where((e) => e.isMismatch()).toList();

  /// The balance owed to each seller after missing items are taken off, the
  /// seller in the buyer's own unit first (for example Maya: $55 becomes $30
  /// when the desk is missing).
  List<SellerBalance> balancesBySeller() {
    final bySeller = <String, List<MoveInEntry>>{};
    for (final e in entries) {
      bySeller.putIfAbsent(e.sellerId, () => []).add(e);
    }
    final list = [
      for (final MapEntry(key: sellerId, value: list) in bySeller.entries)
        SellerBalance(
          sellerId: sellerId,
          sellerName: list.first.sellerName,
          unitLabel: list.first.sellerUnitLabel,
          isSameUnit: list.first.isSameUnit,
          dealIds: [for (final e in list) e.dealId],
          amountCents: list.fold(0, (sum, e) => sum + e.adjustedBalanceCents()),
          originalCents: list.fold(0, (sum, e) => sum + e.originalBalanceCents),
        ),
    ]..sort((a, b) => a.isSameUnit == b.isSameUnit ? a.sellerName.compareTo(b.sellerName) : (a.isSameUnit ? -1 : 1));
    return list;
  }

  int totalDueCents() => entries.fold(0, (sum, e) => sum + e.adjustedBalanceCents());

  Map<String, dynamic> toMap() => {
        'buyerId': buyerId,
        'buyerHandoffId': id,
        'addressId': addressId,
        'entries': [for (final e in entries) e.toMap()],
        'dealIds': dealIds,
        'status': status.name,
        'startedAt': startedAt,
        'confirmedAt': confirmedAt,
      };

  factory MoveInCheck.fromMap(String id, Map<String, dynamic> data) => MoveInCheck(
        id: id,
        buyerId: data['buyerId'] as String? ?? '',
        addressId: data['addressId'] as String? ?? '',
        entries: [
          for (final e in (data['entries'] as List?) ?? const []) MoveInEntry.fromMap(Map<String, dynamic>.from(e as Map)),
        ],
        status: MoveInStatus.fromName(data['status'] as String?),
        startedAt: (data['startedAt'] as DateTime?)?.toUtc(),
        confirmedAt: (data['confirmedAt'] as DateTime?)?.toUtc(),
      );
}
