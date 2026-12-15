import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/user.dart';
import 'repository.dart';

/// Users and their public profiles (FR-4, FR-38).
abstract interface class UserRepository implements Repository<User> {
  /// Finds a user by email. Security rules only allow this for your own email.
  Future<User?> getByEmail(String email);

  /// Name and photo of another student, for listings, requests, and chats.
  Future<PublicProfile?> getPublicProfile(String userId);
}

/// Writes every user to two documents in one batch:
/// `users/{id}` (private, owner only) and `publicProfiles/{id}` (name and photo).
class FirestoreUserRepository extends FirestoreRepository<User> implements UserRepository {
  /// Creates the repository on [firestore].
  FirestoreUserRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.users);

  CollectionReference<Map<String, dynamic>> get _publicProfiles =>
      firestore.collection(FirestorePaths.publicProfiles);

  @override
  User fromMap(String id, Map<String, dynamic> data) => User.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(User entity) => entity.toMap();

  @override
  String idOf(User entity) => entity.id;

  @override
  Future<String> create(User entity) async {
    await _writeBoth(entity);
    return entity.id;
  }

  @override
  Future<void> update(User entity) => _writeBoth(entity);

  @override
  Future<void> delete(String id) async {
    final batch = firestore.batch()
      ..delete(collection.doc(id))
      ..delete(_publicProfiles.doc(id));
    await batch.commit();
  }

  @override
  Future<User?> getByEmail(String email) async {
    final result = await collection.where('email', isEqualTo: email).limit(1).get();
    if (result.docs.isEmpty) return null;
    return fromSnapshot(result.docs.first);
  }

  @override
  Future<PublicProfile?> getPublicProfile(String userId) async {
    final snapshot = await _publicProfiles.doc(userId).get();
    final data = snapshot.data();
    return data == null ? null : PublicProfile.fromMap(userId, data);
  }

  Future<void> _writeBoth(User user) async {
    final batch = firestore.batch()
      ..set(collection.doc(user.id), toMap(user), SetOptions(merge: true))
      ..set(_publicProfiles.doc(user.id), user.toPublicProfile().toMap());
    await batch.commit();
  }
}
