import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/request.dart';
import 'repository.dart';

/// Buyers' requests (FR-15 to FR-19).
///
/// Security rules let a buyer read only their own requests and a seller only
/// requests on their items, so every query filters on `buyerId` or `sellerId`.
/// Queries use equality filters only and sort on the phone, so no composite
/// index is needed.
abstract interface class RequestRepository implements Repository<Request> {
  /// Every request on one of the seller's items, oldest first (FR-16).
  Stream<List<Request>> watchForItem(String itemId, {required String sellerId});

  /// Reads every request on one of the seller's items once, oldest first.
  Future<List<Request>> findForItem(String itemId, {required String sellerId});

  /// Every request on any of the seller's items, for counts on My items (FR-23).
  Stream<List<Request>> watchForSeller(String sellerId);

  /// The buyer's requests, newest first.
  Stream<List<Request>> watchForBuyer(String buyerId);

  /// The buyer's request on this item that is still in play, if any.
  Future<Request?> findActiveForBuyer(String itemId, String buyerId);
}

/// `requests/{id}`.
class FirestoreRequestRepository extends FirestoreRepository<Request> implements RequestRepository {
  /// Creates the repository on [firestore].
  FirestoreRequestRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.requests);

  @override
  Request fromMap(String id, Map<String, dynamic> data) => Request.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Request entity) => entity.toMap();

  @override
  String idOf(Request entity) => entity.id;

  Query<Map<String, dynamic>> _forItem(String itemId, String sellerId) =>
      collection.where('itemId', isEqualTo: itemId).where('sellerId', isEqualTo: sellerId);

  List<Request> _sorted(QuerySnapshot<Map<String, dynamic>> snapshot, {bool newestFirst = false}) {
    final list = snapshot.docs.map(fromSnapshot).whereType<Request>().toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return newestFirst ? list.reversed.toList() : list;
  }

  @override
  Stream<List<Request>> watchForItem(String itemId, {required String sellerId}) =>
      _forItem(itemId, sellerId).snapshots().map(_sorted);

  @override
  Future<List<Request>> findForItem(String itemId, {required String sellerId}) async =>
      _sorted(await _forItem(itemId, sellerId).get());

  @override
  Stream<List<Request>> watchForSeller(String sellerId) =>
      collection.where('sellerId', isEqualTo: sellerId).snapshots().map(_sorted);

  @override
  Stream<List<Request>> watchForBuyer(String buyerId) => collection
      .where('buyerId', isEqualTo: buyerId)
      .snapshots()
      .map((snapshot) => _sorted(snapshot, newestFirst: true));

  @override
  Future<Request?> findActiveForBuyer(String itemId, String buyerId) async {
    final result = await collection.where('buyerId', isEqualTo: buyerId).where('itemId', isEqualTo: itemId).get();
    for (final request in _sorted(result, newestFirst: true)) {
      if (request.isActive()) return request;
    }
    return null;
  }
}
