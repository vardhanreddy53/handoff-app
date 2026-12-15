import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/address.dart';
import 'repository.dart';

/// Addresses and who has joined each one (FR-5, NFR-3).
abstract interface class AddressRepository implements Repository<Address> {
  /// Reads the Address saved under [normalizedKey], or null if no one has added it yet.
  Future<Address?> findByKey(String normalizedKey);

  /// Returns the existing Address with this key, or saves [address] if there is none.
  /// `created` is true when [address] was saved.
  Future<({Address address, bool created})> getOrCreate(Address address);

  /// Records that [userId] has joined [addressId]. Security rules use this to
  /// show unit numbers and items only to people at the address (NFR-3).
  Future<void> addMember(String addressId, String userId);
}

/// `addresses/{normalizedKey}`, with members in `addresses/{id}/members/{userId}`.
class FirestoreAddressRepository extends FirestoreRepository<Address> implements AddressRepository {
  /// Creates the repository on [firestore].
  FirestoreAddressRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.addresses);

  @override
  Address fromMap(String id, Map<String, dynamic> data) => Address.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Address entity) => entity.toMap();

  @override
  String idOf(Address entity) => entity.id;

  @override
  Future<Address?> findByKey(String normalizedKey) => getById(normalizedKey);

  @override
  Future<({Address address, bool created})> getOrCreate(Address address) {
    final ref = collection.doc(address.id);
    return firestore.runTransaction((tx) async {
      final existing = fromSnapshot(await tx.get(ref));
      if (existing != null) return (address: existing, created: false);
      tx.set(ref, toMap(address));
      return (address: address, created: true);
    });
  }

  @override
  Future<void> addMember(String addressId, String userId) => collection
      .doc(addressId)
      .collection(FirestorePaths.members)
      .doc(userId)
      .set({'userId': userId, 'joinedAt': FieldValue.serverTimestamp()});
}
