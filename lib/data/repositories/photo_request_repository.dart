import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/photo_request.dart';
import 'repository.dart';

/// Buyers asking for more photos (FR-12).
abstract interface class PhotoRequestRepository implements Repository<PhotoRequest> {
  /// Open requests on one of the seller's items, oldest first. Filters on
  /// [sellerId] too, because security rules only let the seller list them.
  Stream<List<PhotoRequest>> watchOpenForItem(String itemId, {required String sellerId});

  /// Reads the open requests on one of the seller's items once, oldest first.
  Future<List<PhotoRequest>> findOpenForItem(String itemId, {required String sellerId});
}

/// `photoRequests/{id}`.
class FirestorePhotoRequestRepository extends FirestoreRepository<PhotoRequest> implements PhotoRequestRepository {
  /// Creates the repository on [firestore].
  FirestorePhotoRequestRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.photoRequests);

  @override
  PhotoRequest fromMap(String id, Map<String, dynamic> data) => PhotoRequest.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(PhotoRequest entity) => entity.toMap();

  @override
  String idOf(PhotoRequest entity) => entity.id;

  Query<Map<String, dynamic>> _open(String itemId, String sellerId) => collection
      .where('itemId', isEqualTo: itemId)
      .where('sellerId', isEqualTo: sellerId)
      .where('status', isEqualTo: PhotoRequestStatus.open.name);

  List<PhotoRequest> _oldestFirst(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(fromSnapshot).whereType<PhotoRequest>().toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Stream<List<PhotoRequest>> watchOpenForItem(String itemId, {required String sellerId}) =>
      _open(itemId, sellerId).snapshots().map(_oldestFirst);

  @override
  Future<List<PhotoRequest>> findOpenForItem(String itemId, {required String sellerId}) async =>
      _oldestFirst(await _open(itemId, sellerId).get());
}
