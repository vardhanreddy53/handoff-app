import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/item.dart';
import 'repository.dart';

/// Listings (FR-8 to FR-14).
///
/// Queries use equality filters only and sort on the phone, so no composite
/// index is needed. `findExpiringBefore` from the class diagram is used only by
/// the scheduled expiry function (FR-25), so it lives in `functions/`.
abstract interface class ItemRepository implements Repository<Item> {
  /// A new item id, so photos and the item can be saved under the same id.
  String newId();

  /// Published items at an address that buyers can see, newest first (FR-13).
  /// Pass [unitId] to show one unit only.
  Stream<List<Item>> watchAvailable(String addressId, {String? unitId});

  /// Everything the seller has listed, newest first, without removed items (FR-23).
  Stream<List<Item>> watchForSeller(String sellerId);
}

/// `items/{id}`.
class FirestoreItemRepository extends FirestoreRepository<Item> implements ItemRepository {
  /// Creates the repository on [firestore].
  FirestoreItemRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.items);

  @override
  Item fromMap(String id, Map<String, dynamic> data) => Item.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Item entity) => entity.toMap();

  @override
  String idOf(Item entity) => entity.id;

  @override
  String newId() => collection.doc().id;

  /// Leaves out `expiresAt`: after an item is created, Cloud Functions keep it
  /// in step with the seller's move-out (FR-25), so an edit made from an older
  /// copy never moves it back.
  @override
  Future<void> update(Item entity) =>
      collection.doc(entity.id).set(entity.toMap()..remove('expiresAt'), SetOptions(merge: true));

  @override
  Stream<List<Item>> watchAvailable(String addressId, {String? unitId}) {
    var query = collection
        .where('addressId', isEqualTo: addressId)
        .where('status', isEqualTo: ItemStatus.available.name);
    if (unitId != null) query = query.where('unitId', isEqualTo: unitId);
    return query.snapshots().map((snapshot) => _newestFirst(snapshot.docs.map(fromSnapshot).whereType<Item>()));
  }

  @override
  Stream<List<Item>> watchForSeller(String sellerId) =>
      collection.where('sellerId', isEqualTo: sellerId).snapshots().map(
            (snapshot) => _newestFirst(
              snapshot.docs.map(fromSnapshot).whereType<Item>().where((i) => i.status != ItemStatus.removed),
            ),
          );

  static List<Item> _newestFirst(Iterable<Item> items) =>
      items.toList()..sort((a, b) => (b.publishedAt ?? b.createdAt).compareTo(a.publishedAt ?? a.createdAt));
}
