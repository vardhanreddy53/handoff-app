import '../core/errors/app_exception.dart';
import '../data/models/item.dart';
import '../data/models/report.dart';
import '../data/repositories/report_repository.dart';

/// Reporting a listing (US-4, FR-31). A reported listing is hidden from
/// everyone but its seller at once, until it is reviewed.
///
/// Reviews happen in the Firebase console: setting a report's status to
/// `dismissed` or `actionTaken` lists the item again or removes it (the
/// `applyReportReview` Cloud Function). Reporting a person is FR-32, Backlog.
class ReportService {
  /// Creates the service with the report repository. [clock] sets the current time in tests.
  ReportService({required this._reports, DateTime Function()? clock})
      : _now = clock ?? (() => DateTime.now().toUtc());

  final ReportRepository _reports;
  final DateTime Function() _now;

  /// Reports [item] for [reason] and hides it, then returns the saved report.
  ///
  /// Throws [AppException] for the user's own listing, a listing that is no
  /// longer up, a second report, or details that are too long. [details] is
  /// required when [reason] is Other.
  Future<Report> reportListing(
    Item item, {
    required String reporterId,
    required ReportReason reason,
    String? details,
  }) async {
    if (item.sellerId == reporterId) {
      throw const AppException("You can't report your own listing.", kind: AppErrorKind.validation);
    }
    if (!item.isAvailable()) {
      throw const AppException('This listing is no longer up.', kind: AppErrorKind.validation);
    }
    final trimmed = details?.trim();
    final note = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    if (note != null && note.length > Report.maxDetailsLength) {
      throw const AppException('Keep it under ${Report.maxDetailsLength} characters.', kind: AppErrorKind.validation);
    }
    if (reason == ReportReason.other && note == null) {
      throw const AppException("Tell us what's wrong with this listing.", kind: AppErrorKind.validation);
    }

    final report = Report(
      id: Report.idFor(item.id, reporterId),
      itemId: item.id,
      sellerId: item.sellerId,
      addressId: item.addressId,
      itemTitle: item.title,
      reporterId: reporterId,
      reason: reason,
      details: note,
      createdAt: _now(),
    );
    await _reports.submit(report);
    return report;
  }
}
