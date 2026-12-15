// Model: BalancePayment, PaymentMethod, PaymentStatus, SellerBalance. Mark paid with a recorded method, seller confirms (FR-28).

import 'move_in_check.dart';

/// How a buyer paid. Only recorded: these never open Venmo or Zelle, and
/// Handoff never holds or moves money (FR-21, FR-22, FR-29).
enum PaymentMethod {
  /// Paid with Venmo.
  venmo('Venmo'),
  /// Paid with Zelle.
  zelle('Zelle'),
  /// Paid in cash.
  cash('Cash');

  const PaymentMethod(this.label);

  /// The name shown in the app, for example "Venmo".
  final String label;

  /// The method stored as [name], or null if there is none.
  static PaymentMethod? fromName(String? name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}

/// Where a balance payment stands (FR-28).
enum PaymentStatus {
  /// Owed, not paid yet.
  due,

  /// The buyer says it's paid; the seller checks.
  markedPaid,

  /// The seller got it. The deals are complete.
  confirmed,

  /// Every item from this seller was missing, or already paid in full.
  nothingToPay;

  /// The status stored as [name]. Unknown values read as [due].
  static PaymentStatus fromName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => due);
}

/// One item on a balance, copied from the move-in check so the seller sees
/// what was missing or didn't match (FR-26).
class BalanceLine {
  /// Creates one line of a balance.
  const BalanceLine({
    required this.dealId,
    required this.itemId,
    required this.itemTitle,
    required this.originalCents,
    required this.amountCents,
    this.missing = false,
    this.mismatch = false,
    this.note,
  });

  /// The line for one answered move-in entry.
  factory BalanceLine.fromEntry(MoveInEntry e) => BalanceLine(
        dealId: e.dealId,
        itemId: e.itemId,
        itemTitle: e.itemTitle,
        originalCents: e.originalBalanceCents,
        amountCents: e.adjustedBalanceCents(),
        missing: e.isMissing(),
        mismatch: e.isMismatch(),
        note: e.isMismatch() ? e.note?.trim() : null,
      );

  /// The deal this item was bought in.
  final String dealId;
  /// The id of the bought item.
  final String itemId;
  /// The item's title, as the listing showed it.
  final String itemTitle;
  /// Cents owed for this item before the move-in check.
  final int originalCents;
  /// Cents owed for this item after the check. Zero when it was missing.
  final int amountCents;
  /// The buyer marked the item missing.
  final bool missing;
  /// The item was there but didn't match the photos.
  final bool mismatch;
  /// What didn't match. Null unless [mismatch] is true.
  final String? note;

  /// The Firestore fields for this line.
  Map<String, dynamic> toMap() => {
        'dealId': dealId,
        'itemId': itemId,
        'itemTitle': itemTitle,
        'originalCents': originalCents,
        'amountCents': amountCents,
        'missing': missing,
        'mismatch': mismatch,
        'note': note,
      };

  /// Reads a line stored inside a balance payment.
  factory BalanceLine.fromMap(Map<String, dynamic> data) => BalanceLine(
        dealId: data['dealId'] as String? ?? '',
        itemId: data['itemId'] as String? ?? '',
        itemTitle: data['itemTitle'] as String? ?? '',
        originalCents: (data['originalCents'] as num?)?.toInt() ?? 0,
        amountCents: (data['amountCents'] as num?)?.toInt() ?? 0,
        missing: data['missing'] as bool? ?? false,
        mismatch: data['mismatch'] as bool? ?? false,
        note: data['note'] as String?,
      );
}

/// The balance one buyer owes one seller after the move-in check (FR-28).
/// Stored in `balancePayments/{buyerHandoffId}_{sellerId}`. The buyer pays
/// outside the app and marks it paid; the seller confirms, which completes
/// the deals.
class BalancePayment {
  /// Creates a balance. The status starts as due, or as nothing to pay when
  /// [amountCents] is zero.
  BalancePayment({
    required this.buyerId,
    required this.sellerId,
    required this.buyerHandoffId,
    required this.lines,
    required this.amountCents,
    required this.createdAt,
    this.buyerName = '',
    this.sellerName = '',
    this.sellerUnitLabel = '',
    this.isSameUnit = false,
    PaymentStatus? status,
    this.method,
    this.buyerMarkedPaidAt,
    this.sellerConfirmedAt,
  }) : status = status ?? (amountCents == 0 ? PaymentStatus.nothingToPay : PaymentStatus.due);

  /// The balance for one seller from a confirmed check.
  factory BalancePayment.fromCheck(MoveInCheck check, SellerBalance balance, {required String buyerName, required DateTime now}) =>
      BalancePayment(
        buyerId: check.buyerId,
        sellerId: balance.sellerId,
        buyerHandoffId: check.buyerHandoffId,
        buyerName: buyerName,
        sellerName: balance.sellerName,
        sellerUnitLabel: balance.unitLabel,
        isSameUnit: balance.isSameUnit,
        lines: [
          for (final e in check.entries.where((e) => e.sellerId == balance.sellerId)) BalanceLine.fromEntry(e),
        ],
        amountCents: balance.amountCents,
        createdAt: now,
      );

  /// The document id for one buyer's handoff and one seller.
  static String idFor(String buyerHandoffId, String sellerId) => '${buyerHandoffId}_$sellerId';

  /// The buyer's user id.
  final String buyerId;
  /// The seller's user id.
  final String sellerId;
  /// The buyer's moving-in handoff that the move-in check belongs to.
  final String buyerHandoffId;
  /// The buyer's name, shown to the seller.
  final String buyerName;
  /// The seller's name, shown to the buyer.
  final String sellerName;
  /// The seller's unit, for example "Unit 1".
  final String sellerUnitLabel;
  /// The buyer is moving into the seller's own unit.
  final bool isSameUnit;
  /// One line per item bought from this seller.
  final List<BalanceLine> lines;
  /// Cents the buyer still owes this seller after the move-in check.
  final int amountCents;
  /// Where the payment stands.
  PaymentStatus status;
  /// How the buyer says they paid. Null until they mark it paid.
  PaymentMethod? method;
  /// When the move-in check created this balance, in UTC.
  final DateTime createdAt;
  /// When the buyer marked it paid. Null until then.
  DateTime? buyerMarkedPaidAt;
  /// When the seller confirmed the money arrived. Null until then.
  DateTime? sellerConfirmedAt;

  /// The document id: `{buyerHandoffId}_{sellerId}`.
  String get id => idFor(buyerHandoffId, sellerId);

  /// The deals this balance covers. Security rules check them.
  List<String> get dealIds => [for (final l in lines) l.dealId];

  /// Paid and confirmed, or nothing to pay.
  bool get isSettled => status == PaymentStatus.confirmed || status == PaymentStatus.nothingToPay;

  /// "I've paid $30" with how the buyer paid. Recorded only (FR-28).
  void markPaid(PaymentMethod method, DateTime now) {
    if (status != PaymentStatus.due) throw StateError('Nothing due to mark paid');
    this.method = method;
    status = PaymentStatus.markedPaid;
    buyerMarkedPaidAt = now;
  }

  /// The seller says the money arrived. The deals are then complete (FR-28).
  void confirmReceived(DateTime now) {
    if (status != PaymentStatus.markedPaid) throw StateError('The buyer has not marked it paid');
    status = PaymentStatus.confirmed;
    sellerConfirmedAt = now;
  }

  /// The Firestore fields for this balance.
  Map<String, dynamic> toMap() => {
        'buyerId': buyerId,
        'sellerId': sellerId,
        'buyerHandoffId': buyerHandoffId,
        'buyerName': buyerName,
        'sellerName': sellerName,
        'sellerUnitLabel': sellerUnitLabel,
        'isSameUnit': isSameUnit,
        'lines': [for (final l in lines) l.toMap()],
        'dealIds': dealIds,
        'amountCents': amountCents,
        'status': status.name,
        'method': method?.name,
        'createdAt': createdAt,
        'buyerMarkedPaidAt': buyerMarkedPaidAt,
        'sellerConfirmedAt': sellerConfirmedAt,
      };

  /// Reads a stored balance. The id is rebuilt from the buyer handoff and seller.
  factory BalancePayment.fromMap(Map<String, dynamic> data) {
    DateTime? date(String key) => (data[key] as DateTime?)?.toUtc();
    return BalancePayment(
      buyerId: data['buyerId'] as String? ?? '',
      sellerId: data['sellerId'] as String? ?? '',
      buyerHandoffId: data['buyerHandoffId'] as String? ?? '',
      buyerName: data['buyerName'] as String? ?? '',
      sellerName: data['sellerName'] as String? ?? '',
      sellerUnitLabel: data['sellerUnitLabel'] as String? ?? '',
      isSameUnit: data['isSameUnit'] as bool? ?? false,
      lines: [
        for (final l in (data['lines'] as List?) ?? const []) BalanceLine.fromMap(Map<String, dynamic>.from(l as Map)),
      ],
      amountCents: (data['amountCents'] as num?)?.toInt() ?? 0,
      status: PaymentStatus.fromName(data['status'] as String?),
      method: PaymentMethod.fromName(data['method'] as String?),
      createdAt: date('createdAt') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      buyerMarkedPaidAt: date('buyerMarkedPaidAt'),
      sellerConfirmedAt: date('sellerConfirmedAt'),
    );
  }
}
