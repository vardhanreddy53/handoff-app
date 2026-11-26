/// Why a listing was reported (FR-31), in the words the report sheet shows.
enum ReportReason {
  doesNotMatchPhotos("It doesn't match the photos"),
  unsafeOrProhibited("It's unsafe or not allowed"),
  spamOrDuplicate("It's spam or a duplicate"),
  other('Something else');

  const ReportReason(this.label);

  final String label;

  static ReportReason fromName(String? name) =>
      ReportReason.values.firstWhere((r) => r.name == name, orElse: () => ReportReason.other);
}

/// Where a report stands. Reviews happen in the Firebase console: setting
/// `dismissed` lists the item again, and `actionTaken` removes it (the
/// `applyReportReview` Cloud Function does both).
enum ReportStatus {
  pending,
  dismissed,
  actionTaken;

  static ReportStatus fromName(String? name) =>
      ReportStatus.values.firstWhere((s) => s.name == name, orElse: () => ReportStatus.pending);
}

/// A student's report of a listing (US-4, FR-31). The listing is hidden from
/// everyone but its seller until the report is reviewed. Only the reporter
/// can read it, so the seller never learns who reported.
///
/// One report per person per listing, so the id is `{itemId}_{reporterId}`.
/// Item title, seller, and address are copied in for the reviewer.
class Report {
  Report({
    required this.id,
    required this.itemId,
    required this.sellerId,
    required this.addressId,
    required this.itemTitle,
    required this.reporterId,
    required this.reason,
    required this.createdAt,
    this.details,
    this.status = ReportStatus.pending,
    this.reviewerNote,
    this.reviewedAt,
  });

  static const int maxDetailsLength = 500;

  final String id;
  final String itemId;
  final String sellerId;
  final String addressId;
  final String itemTitle;
  final String reporterId;
  final ReportReason reason;
  final String? details;
  ReportStatus status;
  String? reviewerNote;
  final DateTime createdAt;
  DateTime? reviewedAt;

  static String idFor(String itemId, String reporterId) => '${itemId}_$reporterId';

  bool get isPending => status == ReportStatus.pending;

  /// The reviewer's decision.
  void resolve(ReportStatus outcome, String? note, DateTime now) {
    if (outcome == ReportStatus.pending) throw ArgumentError('A review ends in dismissed or actionTaken');
    status = outcome;
    reviewerNote = note;
    reviewedAt = now;
  }

  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'sellerId': sellerId,
        'addressId': addressId,
        'itemTitle': itemTitle,
        'reporterId': reporterId,
        'reason': reason.name,
        'details': details,
        'status': status.name,
        'reviewerNote': reviewerNote,
        'createdAt': createdAt,
        'reviewedAt': reviewedAt,
      };

  factory Report.fromMap(String id, Map<String, dynamic> data) => Report(
        id: id,
        itemId: data['itemId'] as String? ?? '',
        sellerId: data['sellerId'] as String? ?? '',
        addressId: data['addressId'] as String? ?? '',
        itemTitle: data['itemTitle'] as String? ?? '',
        reporterId: data['reporterId'] as String? ?? '',
        reason: ReportReason.fromName(data['reason'] as String?),
        details: data['details'] as String?,
        status: ReportStatus.fromName(data['status'] as String?),
        reviewerNote: data['reviewerNote'] as String?,
        createdAt: data['createdAt'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        reviewedAt: data['reviewedAt'] as DateTime?,
      );
}
