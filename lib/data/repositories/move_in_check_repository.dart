import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/move_in_check.dart';
import 'repository.dart';

/// The buyer's move-in checks (FR-26), one per moving-in handoff. Only the
/// buyer can read or change theirs. `getForHandoff` from the class diagram is
/// `getById(buyerHandoffId)`, since the check's id is the handoff's.
abstract interface class MoveInCheckRepository implements Repository<MoveInCheck> {}

/// `moveInChecks/{buyerHandoffId}`.
class FirestoreMoveInCheckRepository extends FirestoreRepository<MoveInCheck> implements MoveInCheckRepository {
  /// Creates the repository on [firestore].
  FirestoreMoveInCheckRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.moveInChecks);

  @override
  MoveInCheck fromMap(String id, Map<String, dynamic> data) => MoveInCheck.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(MoveInCheck entity) => entity.toMap();

  @override
  String idOf(MoveInCheck entity) => entity.id;
}
