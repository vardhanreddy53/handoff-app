import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/balance_payment.dart';
import 'repository.dart';

/// Balances owed after the move-in check, one per buyer handoff and seller
/// (FR-28). Rules let only that buyer and that seller read one, so queries
/// filter on `buyerId` or `sellerId`.
abstract interface class BalancePaymentRepository implements Repository<BalancePayment> {
  /// The buyer's balances for one move-in, the seller in their own unit first.
  Stream<List<BalancePayment>> watchForBuyerHandoff(String buyerId, String buyerHandoffId);

  /// Balances buyers owe this seller, newest first.
  Stream<List<BalancePayment>> watchForSeller(String sellerId);
}

/// `balancePayments/{buyerHandoffId}_{sellerId}`.
class FirestoreBalancePaymentRepository extends FirestoreRepository<BalancePayment>
    implements BalancePaymentRepository {
  /// Creates the repository on [firestore].
  FirestoreBalancePaymentRepository(FirebaseFirestore firestore) : super(firestore, FirestorePaths.balancePayments);

  @override
  BalancePayment fromMap(String id, Map<String, dynamic> data) => BalancePayment.fromMap(data);

  @override
  Map<String, dynamic> toMap(BalancePayment entity) => entity.toMap();

  @override
  String idOf(BalancePayment entity) => entity.id;

  @override
  Stream<List<BalancePayment>> watchForBuyerHandoff(String buyerId, String buyerHandoffId) => collection
      .where('buyerId', isEqualTo: buyerId)
      .where('buyerHandoffId', isEqualTo: buyerHandoffId)
      .snapshots()
      .map((s) => s.docs.map(fromSnapshot).whereType<BalancePayment>().toList()
        ..sort((a, b) => a.isSameUnit == b.isSameUnit ? a.sellerName.compareTo(b.sellerName) : (a.isSameUnit ? -1 : 1)));

  @override
  Stream<List<BalancePayment>> watchForSeller(String sellerId) => collection
      .where('sellerId', isEqualTo: sellerId)
      .snapshots()
      .map((s) => s.docs.map(fromSnapshot).whereType<BalancePayment>().toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
}
