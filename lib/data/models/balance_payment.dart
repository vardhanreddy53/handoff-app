// Model: BalancePayment, PaymentMethod, PaymentStatus, SellerBalance. Mark paid with a recorded method, seller confirms (FR-28).

import 'move_in_check.dart';

/// How a buyer paid. Only recorded: these never open Venmo or Zelle, and
/// Handoff never holds or moves money (FR-21, FR-22, FR-29).
enum PaymentMethod {
  venmo('Venmo'),
  zelle('Zelle'),
  cash('Cash');

  const PaymentMethod(this.label);

  final String label;

  static PaymentMethod? fromName(String? name) {
    for (final m in values) {
      if (m.name == name) return m;
    }
    return null;
  }
}

enum PaymentStatus {
  /// Owed, not paid yet.
  due,

  /// The buyer says it's paid; the seller checks.
  markedPaid,

  /// The seller got it. The deals are complete.
  confirmed,

  /// Every item from this seller was missing, or already paid in full.
  nothingToPay;

  static PaymentStatus fromName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => due);
}

/// One item on a balance, copied from the move-in check so the seller sees
/// what was missing or didn't match (FR-26).
class BalanceLine {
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

  final String dealId;
  final String itemId;
  final String itemTitle;
  final int originalCents;
  final int amountCents;
  final bool missing;
  final bool mismatch;
  final String? note;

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

  static String idFor(String buyerHandoffId, String sellerId) => '${buyerHandoffId}_$sellerId';

  final String buyerId;
  final String sellerId;
  final String buyerHandoffId;
  final String buyerName;
  final String sellerName;
  final String sellerUnitLabel;
  final bool isSameUnit;
  final List<BalanceLine> lines;
  final int amountCents;
  PaymentStatus status;
  PaymentMethod? method;
  final DateTime createdAt;
  DateTime? buyerMarkedPaidAt;
  DateTime? sellerConfirmedAt;

  String get id => idFor(buyerHandoffId, sellerId);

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

  void confirmReceived(DateTime now) {
    if (status != PaymentStatus.markedPaid) throw StateError('The buyer has not marked it paid');
    status = PaymentStatus.confirmed;
    sellerConfirmedAt = now;
  }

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
