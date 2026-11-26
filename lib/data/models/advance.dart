// Model: Advance, AdvanceStatus. Set by seller, change requests, recorded payment method, $0 goes straight to sold (FR-21).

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
/// price (FR-21). Paid outside the app; Handoff only records it (FR-22).
/// Part of a Deal. Sending, confirming, and changing it come with the
/// advance screens (Sprint 4).
class Advance {
  Advance({
    required this.requestedCents,
    this.status = AdvanceStatus.notSent,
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

  Map<String, dynamic> toMap() => {
        'requestedCents': requestedCents,
        'status': status.name,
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
