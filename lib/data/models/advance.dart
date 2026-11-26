// Model: Advance, AdvanceStatus. Set by seller, change requests, recorded payment method, $0 goes straight to sold (FR-21).

import 'balance_payment.dart';

enum AdvanceStatus {
  notSent,

  /// A $0 advance: confirming sells the item at once.
  notNeeded,
  sent,
  received,
  notReceived;

  static AdvanceStatus fromName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => notSent);
}

/// The payment the seller asks for when accepting, from $0 to the agreed
/// price (FR-21). Paid outside the app; Handoff only records that the buyer
/// says they sent it, how, and whether the seller got it (FR-22). Part of a Deal.
class Advance {
  Advance({
    required this.requestedCents,
    this.status = AdvanceStatus.notSent,
    this.method,
    this.sentCents,
    this.attempts = 0,
    this.changeRequestedCents,
    this.changeRequestNote,
    this.sentAt,
    this.confirmedAt,
    this.notReceivedAt,
  });

  int requestedCents;
  AdvanceStatus status;

  /// How the buyer says they paid. Recorded only (FR-21).
  PaymentMethod? method;
  int? sentCents;
  int attempts;
  int? changeRequestedCents;
  String? changeRequestNote;
  DateTime? sentAt;
  DateTime? confirmedAt;
  DateTime? notReceivedAt;

  bool isZero() => requestedCents == 0;

  /// What counts as paid toward the price.
  int amountCents() => sentCents ?? requestedCents;

  /// A $0 advance needs no payment.
  void markNotNeeded(DateTime now) {
    status = AdvanceStatus.notNeeded;
    confirmedAt = now;
  }

  /// The buyer asked for a different amount and the seller hasn't answered.
  bool get hasChangeRequest => changeRequestedCents != null;

  /// The buyer's "I've sent $10", with how they paid. Also used to send again
  /// after "Not received".
  void markSent(PaymentMethod method, DateTime now) {
    status = AdvanceStatus.sent;
    this.method = method;
    sentCents = requestedCents;
    sentAt = now;
  }

  /// The buyer asks the seller for a different advance (FR-21).
  void requestChange(int amountCents, String? note) {
    changeRequestedCents = amountCents;
    changeRequestNote = note;
  }

  /// The seller sets the advance, which also answers any change request.
  void update(int amountCents, int maxCents) {
    if (amountCents < 0 || amountCents > maxCents) throw RangeError.range(amountCents, 0, maxCents, 'amountCents');
    requestedCents = amountCents;
    declineChange();
  }

  /// The seller keeps the amount they asked for.
  void declineChange() {
    changeRequestedCents = null;
    changeRequestNote = null;
  }

  void confirmReceived(DateTime now) {
    status = AdvanceStatus.received;
    confirmedAt = now;
  }

  /// The seller didn't find the payment. The buyer checks and sends again.
  void markNotReceived(DateTime now) {
    status = AdvanceStatus.notReceived;
    attempts++;
    notReceivedAt = now;
  }

  Map<String, dynamic> toMap() => {
        'requestedCents': requestedCents,
        'status': status.name,
        'method': method?.name,
        'sentCents': sentCents,
        'attempts': attempts,
        'changeRequestedCents': changeRequestedCents,
        'changeRequestNote': changeRequestNote,
        'sentAt': sentAt,
        'confirmedAt': confirmedAt,
        'notReceivedAt': notReceivedAt,
      };

  factory Advance.fromMap(Map<String, dynamic> data) {
    DateTime? date(String key) => (data[key] as DateTime?)?.toUtc();
    return Advance(
      requestedCents: (data['requestedCents'] as num?)?.toInt() ?? 0,
      status: AdvanceStatus.fromName(data['status'] as String?),
      method: PaymentMethod.fromName(data['method'] as String?),
      sentCents: (data['sentCents'] as num?)?.toInt(),
      attempts: (data['attempts'] as num?)?.toInt() ?? 0,
      changeRequestedCents: (data['changeRequestedCents'] as num?)?.toInt(),
      changeRequestNote: data['changeRequestNote'] as String?,
      sentAt: date('sentAt'),
      confirmedAt: date('confirmedAt'),
      notReceivedAt: date('notReceivedAt'),
    );
  }
}
