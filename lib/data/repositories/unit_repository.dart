import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/unit.dart';
import 'repository.dart';

/// Units inside an address (FR-5, FR-6).
abstract interface class UnitRepository implements Repository<Unit> {
  /// Reads the unit [normalizedUnit] at [addressId], or null if no one has added it yet.
  Future<Unit?> find(String addressId, String normalizedUnit);
  /// Reads every unit at [addressId].
  Future<List<Unit>> listForAddress(String addressId);

  /// Returns the existing Unit with this id, or saves [unit] if there is none.
  Future<({Unit unit, bool created})> getOrCreate(Unit unit);

  /// How many available items each unit at [addressId] has, keyed by unit id.
  /// Units with no available items are left out.
  Future<Map<String, int>> availableItemCounts(String addressId);
}

/// `units/{addressId}_{normalizedUnit}`.
class FirestoreUnitRepository extends FirestoreRepository<Unit> implements UnitRepository {
  /// Creates the repository on [firestore].
  FirestoreUnitRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.units);

  @override
  Unit fromMap(String id, Map<String, dynamic> data) => Unit.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Unit entity) => entity.toMap();

  @override
  String idOf(Unit entity) => entity.id;

  @override
  Future<Unit?> find(String addressId, String normalizedUnit) => getById(Unit.idFor(addressId, normalizedUnit));

  @override
  Future<List<Unit>> listForAddress(String addressId) async {
    final result = await collection.where('addressId', isEqualTo: addressId).get();
    return result.docs.map(fromSnapshot).whereType<Unit>().toList();
  }

  @override
  Future<({Unit unit, bool created})> getOrCreate(Unit unit) {
    final ref = collection.doc(unit.id);
    return firestore.runTransaction((tx) async {
      final existing = fromSnapshot(await tx.get(ref));
      if (existing != null) return (unit: existing, created: false);
      tx.set(ref, toMap(unit));
      return (unit: unit, created: true);
    });
  }

  /// Reads the `items` collection, which the listing work fills in. It relies on
  /// each item having `addressId`, `unitId`, and `status` fields, with
  /// `status == 'available'` for items shown on Browse.
  @override
  Future<Map<String, int>> availableItemCounts(String addressId) async {
    final result = await firestore
        .collection(FirestorePaths.items)
        .where('addressId', isEqualTo: addressId)
        .where('status', isEqualTo: 'available')
        .get();
    final counts = <String, int>{};
    for (final doc in result.docs) {
      final unitId = doc.data()['unitId'] as String?;
      if (unitId != null) counts[unitId] = (counts[unitId] ?? 0) + 1;
    }
    return counts;
  }
}
