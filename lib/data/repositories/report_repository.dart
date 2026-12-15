import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../../core/errors/app_exception.dart';
import '../models/item.dart';
import '../models/report.dart';
import 'repository.dart';

/// Listing reports (FR-31).
///
/// The app only files reports. Reviewers read and resolve them in the
/// Firebase console, so there is no list query here (security rules refuse it).
abstract interface class ReportRepository implements Repository<Report> {
  /// Saves [report] and hides its item, in one transaction, so a listing is
  /// never reported without being hidden. Throws an [AppException] if this
  /// person already reported it or it is no longer listed.
  Future<void> submit(Report report);
}

/// `reports/{itemId_reporterId}`.
class FirestoreReportRepository extends FirestoreRepository<Report> implements ReportRepository {
  /// Creates the repository on [firestore].
  FirestoreReportRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.reports);

  @override
  Report fromMap(String id, Map<String, dynamic> data) => Report.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Report entity) => entity.toMap();

  @override
  String idOf(Report entity) => entity.id;

  @override
  Future<void> submit(Report report) async {
    try {
      await firestore.runTransaction((t) async {
        final reportRef = collection.doc(report.id);
        final itemRef = firestore.collection(FirestorePaths.items).doc(report.itemId);
        if ((await t.get(reportRef)).exists) {
          throw const AppException('You already reported this listing.', kind: AppErrorKind.validation);
        }
        final item = (await t.get(itemRef)).data();
        if (item == null || item['status'] != ItemStatus.available.name) {
          throw const AppException('This listing is no longer up.', kind: AppErrorKind.validation);
        }
        t
          ..set(reportRef, toMap(report))
          ..update(itemRef, {'status': ItemStatus.hidden.name, 'updatedAt': report.createdAt});
      });
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' =>
          AppException('This listing is no longer up.', kind: AppErrorKind.permission, cause: e),
        _ => AppException("We couldn't send your report. Check your connection and try again.",
            kind: AppErrorKind.network, cause: e),
      };
    }
  }
}
