import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../../core/errors/app_exception.dart';
import '../models/balance_payment.dart';
import '../models/cancellation.dart';
import '../models/deal.dart';
import '../models/item.dart';
import '../models/move_in_check.dart';
import '../models/request.dart';
import 'repository.dart';

/// Reads and writes inside one atomic transaction. Accepting, confirming,
/// passing, and cancelling each change a Deal, its Item, and several Requests
/// together, so none of them can end up half done (FR-18, FR-20, FR-42).
///
/// Read everything first, then write: Firestore requires it.
abstract interface class DealTransaction {
  /// Reads the item with [id], or null if it doesn't exist.
  Future<Item?> item(String id);
  /// Reads the request with [id], or null if it doesn't exist.
  Future<Request?> request(String id);
  /// Reads the deal with [id], or null if it doesn't exist.
  Future<Deal?> deal(String id);

  /// Writes [item] over its stored copy.
  void saveItem(Item item);
  /// Writes [request] over its stored copy.
  void saveRequest(Request request);
  /// Writes [deal], new or changed.
  void saveDeal(Deal deal);
  /// Saves a record of a cancelled deal with a new id (FR-42).
  void addCancellation(Cancellation cancellation);

  /// Puts another buyer's queued request back to open, or closes it, without
  /// reading it: buyers can't read each other's requests (NFR-3).
  void setQueuedStatus(String requestId, RequestStatus status, DateTime now);

  /// Takes a request out of a deal's line, when its buyer withdraws it.
  void removeFromQueue(String dealId, String requestId);

  /// The move-in check and balances, which change with their deals (FR-26, FR-28).
  Future<MoveInCheck?> moveInCheck(String id);
  /// Reads the balance with [id], or null if it doesn't exist.
  Future<BalancePayment?> payment(String id);
  /// Writes [check], new or changed.
  void saveMoveInCheck(MoveInCheck check);
  /// Writes [payment], new or changed.
  void savePayment(BalancePayment payment);
}

/// Deals and their cancellations (FR-18 to FR-21, FR-42).
///
/// `findConfirmWindowExpired` from the class diagram is used only by the
/// scheduled timeout function (FR-20), so it lives in `functions/`.
abstract interface class DealRepository implements Repository<Deal> {
  /// Returns a new, unused deal id without saving anything.
  String newId();

  /// Streams the deals where [buyerId] is the buyer, newest first.
  Stream<List<Deal>> watchForBuyer(String buyerId);

  /// Streams the deals where [sellerId] is the seller, newest first.
  Stream<List<Deal>> watchForSeller(String sellerId);

  /// The buyer's deals, for building the move-in check.
  Future<List<Deal>> findForBuyer(String buyerId);

  /// Runs [action] in one transaction and returns its result.
  ///
  /// Throws [AppException] if Firestore refuses the change or can't be reached.
  Future<T> runTransaction<T>(Future<T> Function(DealTransaction tx) action);
}

/// `deals/{id}`, and `cancellations/{id}` written alongside.
class FirestoreDealRepository extends FirestoreRepository<Deal> implements DealRepository {
  /// Creates the repository on [firestore].
  FirestoreDealRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.deals);

  @override
  Deal fromMap(String id, Map<String, dynamic> data) => Deal.fromMap(id, data);

  @override
  Map<String, dynamic> toMap(Deal entity) => entity.toMap();

  @override
  String idOf(Deal entity) => entity.id;

  @override
  String newId() => collection.doc().id;

  List<Deal> _newestFirst(QuerySnapshot<Map<String, dynamic>> snapshot) =>
      snapshot.docs.map(fromSnapshot).whereType<Deal>().toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Stream<List<Deal>> watchForBuyer(String buyerId) =>
      collection.where('buyerId', isEqualTo: buyerId).snapshots().map(_newestFirst);

  @override
  Stream<List<Deal>> watchForSeller(String sellerId) =>
      collection.where('sellerId', isEqualTo: sellerId).snapshots().map(_newestFirst);

  @override
  Future<List<Deal>> findForBuyer(String buyerId) async =>
      _newestFirst(await collection.where('buyerId', isEqualTo: buyerId).get());

  @override
  Future<T> runTransaction<T>(Future<T> Function(DealTransaction tx) action) async {
    try {
      return await firestore.runTransaction((t) => action(_FirestoreDealTransaction(firestore, t)));
    } on FirebaseException catch (e) {
      throw switch (e.code) {
        'permission-denied' => AppException("You can't change this deal.", kind: AppErrorKind.permission, cause: e),
        'not-found' => AppException('This deal no longer exists.', kind: AppErrorKind.notFound, cause: e),
        _ => AppException("We couldn't save this. Check your connection and try again.",
            kind: AppErrorKind.network, cause: e),
      };
    }
  }
}

class _FirestoreDealTransaction implements DealTransaction {
  _FirestoreDealTransaction(this._db, this._t);

  final FirebaseFirestore _db;
  final Transaction _t;

  DocumentReference<Map<String, dynamic>> _doc(String collection, String id) => _db.collection(collection).doc(id);

  Future<Map<String, dynamic>?> _read(String collection, String id) async {
    final data = (await _t.get(_doc(collection, id))).data();
    return data == null ? null : FirestoreRepository.convertTimestamps(data);
  }

  @override
  Future<Item?> item(String id) async {
    final data = await _read(FirestorePaths.items, id);
    return data == null ? null : Item.fromMap(id, data);
  }

  @override
  Future<Request?> request(String id) async {
    final data = await _read(FirestorePaths.requests, id);
    return data == null ? null : Request.fromMap(id, data);
  }

  @override
  Future<Deal?> deal(String id) async {
    final data = await _read(FirestorePaths.deals, id);
    return data == null ? null : Deal.fromMap(id, data);
  }

  @override
  void saveItem(Item item) => _t.set(_doc(FirestorePaths.items, item.id), item.toMap());

  @override
  void saveRequest(Request request) => _t.set(_doc(FirestorePaths.requests, request.id), request.toMap());

  @override
  void saveDeal(Deal deal) => _t.set(_doc(FirestorePaths.deals, deal.id), deal.toMap());

  @override
  void addCancellation(Cancellation cancellation) =>
      _t.set(_db.collection(FirestorePaths.cancellations).doc(), cancellation.toMap());

  @override
  void setQueuedStatus(String requestId, RequestStatus status, DateTime now) {
    _t.update(_doc(FirestorePaths.requests, requestId), {
      'status': status.name,
      'queuePosition': null,
      'updatedAt': now,
      if (status == RequestStatus.open) 'dealId': null,
      if (status == RequestStatus.closed) 'closedAt': now,
    });
  }

  @override
  Future<MoveInCheck?> moveInCheck(String id) async {
    final data = await _read(FirestorePaths.moveInChecks, id);
    return data == null ? null : MoveInCheck.fromMap(id, data);
  }

  @override
  Future<BalancePayment?> payment(String id) async {
    final data = await _read(FirestorePaths.balancePayments, id);
    return data == null ? null : BalancePayment.fromMap(data);
  }

  @override
  void saveMoveInCheck(MoveInCheck check) => _t.set(_doc(FirestorePaths.moveInChecks, check.id), check.toMap());

  @override
  void savePayment(BalancePayment payment) => _t.set(_doc(FirestorePaths.balancePayments, payment.id), payment.toMap());

  @override
  void removeFromQueue(String dealId, String requestId) {
    _t.update(_doc(FirestorePaths.deals, dealId), {
      'queuedRequestIds': FieldValue.arrayRemove([requestId]),
    });
  }
}
