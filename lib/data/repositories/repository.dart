import 'package:cloud_firestore/cloud_firestore.dart';

/// Base interface every repository implements (class diagram, Section 8).
/// Services depend on these interfaces, so they can be tested with Mockito mocks (NFR-15).
abstract interface class Repository<T> {
  Future<T?> getById(String id);

  /// Emits the latest value whenever it changes, or null if it doesn't exist.
  Stream<T?> watchById(String id);

  /// Saves a new entity and returns its id.
  Future<String> create(T entity);
  Future<void> update(T entity);
  Future<void> delete(String id);
}

/// Shared Firestore implementation of [Repository]. A concrete repository only
/// says which collection it uses and how to convert its entity to and from a map.
///
/// Models stay free of Firestore types: [fromMap] always receives `DateTime`
/// values (Timestamps are converted here), and Firestore stores `DateTime` as a Timestamp.
abstract class FirestoreRepository<T> implements Repository<T> {
  FirestoreRepository(this.firestore, this.collectionPath);

  final FirebaseFirestore firestore;
  final String collectionPath;

  T fromMap(String id, Map<String, dynamic> data);
  Map<String, dynamic> toMap(T entity);

  /// The entity's id, or an empty string to let Firestore choose one on [create].
  String idOf(T entity);

  CollectionReference<Map<String, dynamic>> get collection => firestore.collection(collectionPath);

  T? fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();
    if (data == null) return null;
    return fromMap(snapshot.id, convertTimestamps(data));
  }

  @override
  Future<T?> getById(String id) async => fromSnapshot(await collection.doc(id).get());

  @override
  Stream<T?> watchById(String id) => collection.doc(id).snapshots().map(fromSnapshot);

  @override
  Future<String> create(T entity) async {
    final id = idOf(entity);
    if (id.isEmpty) {
      final ref = await collection.add(toMap(entity));
      return ref.id;
    }
    await collection.doc(id).set(toMap(entity));
    return id;
  }

  @override
  Future<void> update(T entity) => collection.doc(idOf(entity)).set(toMap(entity), SetOptions(merge: true));

  @override
  Future<void> delete(String id) => collection.doc(id).delete();

  /// Replaces every Firestore [Timestamp] in [data], including nested maps and lists, with a `DateTime`.
  static Map<String, dynamic> convertTimestamps(Map<String, dynamic> data) =>
      data.map((key, value) => MapEntry(key, _convert(value)));

  static Object? _convert(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is Map<String, dynamic>) return convertTimestamps(value);
    if (value is List) return value.map(_convert).toList();
    return value;
  }
}
