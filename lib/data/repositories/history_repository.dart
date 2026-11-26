import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/constants/firestore_paths.dart';
import '../models/balance_payment.dart';
import '../models/deal.dart';
import '../models/handoff.dart';
import '../models/item.dart';
import 'repository.dart';

/// What History is built from for one user (FR-39): their finished
/// handoffs, their deals on both sides, the items they listed, and the
/// balances they owed (to tell which bought items were missing).
class HistorySource {
  const HistorySource({
    required this.handoffs,
    required this.boughtDeals,
    required this.soldDeals,
    required this.listedItems,
    required this.payments,
  });

  final List<Handoff> handoffs;
  final List<Deal> boughtDeals;
  final List<Deal> soldDeals;
  final List<Item> listedItems;
  final List<BalancePayment> payments;
}

/// Read-only: History is not stored separately, so this doesn't implement
/// `Repository<T>` (class diagram, Section 8). `listPastHandoffs` from the
/// class diagram is `HistoryService.listPastHandoffs`, built from [load].
abstract interface class HistoryRepository {
  Future<HistorySource> load(String userId);
}

class FirestoreHistoryRepository implements HistoryRepository {
  FirestoreHistoryRepository(this._db);

  final FirebaseFirestore _db;

  /// Every query filters on the user, as the security rules require.
  Future<List<T>> _where<T>(String collection, String field, String userId, T Function(String id, Map<String, dynamic> d) from) async {
    final snapshot = await _db.collection(collection).where(field, isEqualTo: userId).get();
    return [for (final doc in snapshot.docs) from(doc.id, FirestoreRepository.convertTimestamps(doc.data()))];
  }

  @override
  Future<HistorySource> load(String userId) async {
    final handoffs = await _where(FirestorePaths.handoffs, 'userId', userId, Handoff.fromMap);
    final past = handoffs.where((h) => !h.isActive).toList();
    if (past.isEmpty) {
      return const HistorySource(handoffs: [], boughtDeals: [], soldDeals: [], listedItems: [], payments: []);
    }
    final results = await Future.wait([
      _where(FirestorePaths.deals, 'buyerId', userId, Deal.fromMap),
      _where(FirestorePaths.deals, 'sellerId', userId, Deal.fromMap),
      _where(FirestorePaths.items, 'sellerId', userId, Item.fromMap),
      _where(FirestorePaths.balancePayments, 'buyerId', userId, (_, d) => BalancePayment.fromMap(d)),
    ]);
    return HistorySource(
      handoffs: past,
      boughtDeals: results[0].cast<Deal>(),
      soldDeals: results[1].cast<Deal>(),
      listedItems: results[2].cast<Item>(),
      payments: results[3].cast<BalancePayment>(),
    );
  }
}
