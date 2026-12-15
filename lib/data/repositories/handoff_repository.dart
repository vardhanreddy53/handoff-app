import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/handoff.dart';
import 'repository.dart';

/// Each user's handoffs (FR-3).
///
/// `findMovingOutBefore` from the class diagram is used only by the scheduled
/// Cloud Functions (expiry and reminders, FR-25), so it lives in `functions/`.
abstract interface class HandoffRepository implements Repository<Handoff> {
  /// The user's active handoffs, soonest move first. Home shows these (FR-3).
  Stream<List<Handoff>> listForUser(String userId);

  /// The user's active handoff for this unit and role, if they already joined it.
  Future<Handoff?> findActive(String userId, String unitId, HandoffRole role);

  /// The user's active handoff in this role anywhere, if any. A user has at
  /// most one move-out and one move-in at a time.
  Future<Handoff?> findActiveForRole(String userId, HandoffRole role);

  /// The user's active handoff anywhere at this address in this role, for
  /// example the unit a buyer is moving into when they send a request (FR-15).
  Future<Handoff?> findActiveAtAddress(String userId, String addressId, HandoffRole role);
}

/// `handoffs/{id}`.
class FirestoreHandoffRepository extends FirestoreRepository<Handoff> implements HandoffRepository {
  /// Creates the repository on [firestore].
  FirestoreHandoffRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.handoffs);

  @override
  Handoff fromMap(String id, Map<String, dynamic> data) => Handoff.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Handoff entity) => entity.toMap();

  @override
  String idOf(Handoff entity) => entity.id;

  // Filters on userId only and sorts on the phone, so no composite index is needed.
  @override
  Stream<List<Handoff>> listForUser(String userId) =>
      collection.where('userId', isEqualTo: userId).snapshots().map((snapshot) {
        final handoffs = snapshot.docs.map(fromSnapshot).whereType<Handoff>().where((h) => h.isActive).toList()
          ..sort((a, b) => a.moveDate.compareTo(b.moveDate));
        return handoffs;
      });

  @override
  Future<Handoff?> findActive(String userId, String unitId, HandoffRole role) async {
    final result = await collection.where('userId', isEqualTo: userId).where('unitId', isEqualTo: unitId).get();
    for (final doc in result.docs) {
      final handoff = fromSnapshot(doc);
      if (handoff != null && handoff.isActive && handoff.role == role) return handoff;
    }
    return null;
  }

  @override
  Future<Handoff?> findActiveForRole(String userId, HandoffRole role) async {
    final result = await collection.where('userId', isEqualTo: userId).get();
    final active = result.docs
        .map(fromSnapshot)
        .whereType<Handoff>()
        .where((h) => h.isActive && h.role == role)
        .toList()
      ..sort((a, b) => a.moveDate.compareTo(b.moveDate));
    return active.firstOrNull;
  }

  @override
  Future<Handoff?> findActiveAtAddress(String userId, String addressId, HandoffRole role) async {
    final result = await collection.where('userId', isEqualTo: userId).where('addressId', isEqualTo: addressId).get();
    for (final doc in result.docs) {
      final handoff = fromSnapshot(doc);
      if (handoff != null && handoff.isActive && handoff.role == role) return handoff;
    }
    return null;
  }
}
