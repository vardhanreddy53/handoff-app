/// Why a listing was reported (FR-31), in the words the report sheet shows.
enum ReportReason {
  /// The item looks different from its photos.
  doesNotMatchPhotos("It doesn't match the photos"),
  /// The item is unsafe or not allowed.
  unsafeOrProhibited("It's unsafe or not allowed"),
  /// The listing is spam or a copy of another.
  spamOrDuplicate("It's spam or a duplicate"),
  /// Any other reason.
  other('Something else');

  const ReportReason(this.label);

  /// The words the report sheet shows.
  final String label;

  /// The reason stored as [name]. Unknown values read as [other].
  static ReportReason fromName(String? name) =>
      ReportReason.values.firstWhere((r) => r.name == name, orElse: () => ReportReason.other);
}

/// Where a report stands. Reviews happen in the Firebase console: setting
/// `dismissed` lists the item again, and `actionTaken` removes it (the
/// `applyReportReview` Cloud Function does both).
enum ReportStatus {
  /// Waiting for review. The listing stays hidden.
  pending,
  /// Reviewed and dismissed. The item is listed again.
  dismissed,
  /// Reviewed and acted on. The item is removed.
  actionTaken;

  /// The status stored as [name]. Unknown values read as [pending].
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
  /// Creates a report.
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

  /// The longest details text, in characters.
  static const int maxDetailsLength = 500;

  /// The document id: `{itemId}_{reporterId}`.
  final String id;
  /// The reported item.
  final String itemId;
  /// The seller's user id, copied for the reviewer.
  final String sellerId;
  /// The building the item is in, copied for the reviewer.
  final String addressId;
  /// The item's title, copied for the reviewer.
  final String itemTitle;
  /// The user id of the student who reported.
  final String reporterId;
  /// Why the student reported the listing.
  final ReportReason reason;
  /// More words from the reporter. Null when they wrote none.
  final String? details;
  /// Where the review stands.
  ReportStatus status;
  /// The reviewer's note. Null until reviewed.
  String? reviewerNote;
  /// When the student reported, in UTC.
  final DateTime createdAt;
  /// When the reviewer decided. Null until then.
  DateTime? reviewedAt;

  /// The report id for one item and one reporter.
  static String idFor(String itemId, String reporterId) => '${itemId}_$reporterId';

  /// Not reviewed yet.
  bool get isPending => status == ReportStatus.pending;

  /// The reviewer's decision.
  void resolve(ReportStatus outcome, String? note, DateTime now) {
    if (outcome == ReportStatus.pending) throw ArgumentError('A review ends in dismissed or actionTaken');
    status = outcome;
    reviewerNote = note;
    reviewedAt = now;
  }

  /// The Firestore fields for this report.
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

  /// Reads a report stored under [id].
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
