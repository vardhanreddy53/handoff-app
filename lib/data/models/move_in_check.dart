// Model: MoveInCheck, MoveInEntry, MoveInStatus. Here / Matches photos; only missing items change the balance (FR-26).

import 'deal.dart';
import 'photo.dart';

/// How far the buyer is with the move-in check (FR-26).
enum MoveInStatus {
  /// The buyer has not opened the check yet.
  notStarted,
  /// The buyer has started answering.
  inProgress,
  /// The buyer confirmed every answer. The balances are set.
  confirmed;

  /// The status stored as [name]. Unknown values read as [notStarted].
  static MoveInStatus fromName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => notStarted);
}

/// One bought item on move-in day (FR-26). [present] and [matchesPhotos] stay
/// null until the buyer answers, so nothing counts as missing by accident.
/// The seller and item details are copied from the Deal so the check needs
/// no extra reads.
class MoveInEntry {
  /// Creates an entry for one bought item.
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

  /// The most photos the buyer can add to one item.
  static const int maxPhotos = 3;
  /// The longest mismatch note, in characters.
  static const int maxNoteLength = 300;

  /// The deal this item was bought in.
  final String dealId;
  /// The id of the bought item.
  final String itemId;
  /// The seller's user id.
  final String sellerId;
  /// The seller's name.
  final String sellerName;
  /// The seller's unit, for example "Unit 1".
  final String sellerUnitLabel;
  /// The buyer is moving into the seller's own unit.
  final bool isSameUnit;
  /// The item's title.
  final String itemTitle;
  /// The seller's listing photo, to compare with. Null when there is none.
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

  /// The buyer marked the item missing.
  bool isMissing() => present == false;

  /// The item is here but doesn't match the photos.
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

  /// The Firestore fields for this entry.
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

  /// Reads an entry stored inside a move-in check.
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
  /// Creates the balance for one seller.
  const SellerBalance({
    required this.sellerId,
    required this.sellerName,
    required this.unitLabel,
    required this.isSameUnit,
    required this.dealIds,
    required this.amountCents,
    required this.originalCents,
  });

  /// The seller's user id.
  final String sellerId;
  /// The seller's name.
  final String sellerName;
  /// The seller's unit, for example "Unit 1".
  final String unitLabel;
  /// The buyer is moving into this seller's unit. This seller is listed first.
  final bool isSameUnit;
  /// The deals with this seller.
  final List<String> dealIds;

  /// After missing items are taken off.
  final int amountCents;

  /// Before the check.
  final int originalCents;

  /// The buyer owes this seller nothing: every item was missing or already paid in full.
  bool nothingToPay() => amountCents == 0;
}

/// The buyer's move-in check for one moving-in handoff (FR-26). Stored in
/// `moveInChecks/{buyerHandoffId}`, so there is only ever one. [dealIds]
/// lists the entries' deals so security rules can check them.
class MoveInCheck {
  /// Creates a move-in check.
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
  /// The buyer's user id.
  final String buyerId;
  /// The building the buyer is moving into.
  final String addressId;
  /// One entry per sold deal for this buyer.
  final List<MoveInEntry> entries;
  /// How far the buyer is with the check.
  MoveInStatus status;
  /// When the buyer started the check. Null until then.
  DateTime? startedAt;
  /// When the buyer confirmed the check. Null until then.
  DateTime? confirmedAt;

  /// The buyer's moving-in handoff. Same as [id].
  String get buyerHandoffId => id;

  /// The deals in the check, so security rules can check them.
  List<String> get dealIds => [for (final e in entries) e.dealId];

  /// The buyer has confirmed the check.
  bool get isConfirmed => status == MoveInStatus.confirmed;

  /// The entry for [dealId], or null if it is not in the check.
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

  /// How many items the buyer has fully answered.
  int get answeredCount => entries.where((e) => e.isAnswered).length;

  /// Every item is answered and the check is not confirmed yet.
  bool isReadyToConfirm() => !isConfirmed && entries.isNotEmpty && entries.every((e) => e.isAnswered);

  /// Moves a new check to in progress. Does nothing if it already started.
  void start(DateTime now) {
    if (status == MoveInStatus.notStarted) {
      status = MoveInStatus.inProgress;
      startedAt = now;
    }
  }

  /// The buyer confirms the check. Every item needs an answer first.
  void confirm(DateTime now) {
    if (!isReadyToConfirm()) throw StateError('Every item needs an answer first');
    status = MoveInStatus.confirmed;
    confirmedAt = now;
  }

  /// The items the buyer marked missing.
  List<MoveInEntry> missingEntries() => entries.where((e) => e.isMissing()).toList();

  /// The items that are here but don't match the photos.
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

  /// Cents the buyer owes all sellers after missing items are taken off.
  int totalDueCents() => entries.fold(0, (sum, e) => sum + e.adjustedBalanceCents());

  /// The Firestore fields for this check.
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

  /// Reads a check stored under [id].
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
