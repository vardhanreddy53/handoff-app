import '../core/errors/app_exception.dart';
import '../data/models/balance_payment.dart';
import '../data/models/deal.dart';
import '../data/models/item.dart';
import '../data/repositories/balance_payment_repository.dart';
import '../data/repositories/deal_repository.dart';

/// Paying the balance and closing the handoff (FR-28). The buyer pays outside
/// the app, picks how, and marks it paid; the seller confirms, which completes
/// every deal on that balance. Handoff never moves money (FR-22); the method
/// buttons only record it.
///
/// When every seller is settled, a Cloud Function marks the buyer's handoff
/// complete so it moves to History (functions/src/movein).
class PaymentService {
  /// Creates the service with its repositories. [clock] sets the current time in tests.
  PaymentService({required this._deals, required this._payments, DateTime Function()? clock})
      : _now = clock ?? (() => DateTime.now().toUtc());

  final DealRepository _deals;
  final BalancePaymentRepository _payments;
  final DateTime Function() _now;

  /// Streams the buyer's balances for one move-in, the seller in their own unit first.
  Stream<List<BalancePayment>> watchForBuyerHandoff(String buyerId, String buyerHandoffId) =>
      _payments.watchForBuyerHandoff(buyerId, buyerHandoffId);

  /// Streams the balances buyers owe [sellerId], newest first.
  Stream<List<BalancePayment>> watchForSeller(String sellerId) => _payments.watchForSeller(sellerId);

  /// Streams one balance as it changes, or null if it doesn't exist.
  Stream<BalancePayment?> watchPayment(String id) => _payments.watchById(id);

  /// "I've paid $30" with how the buyer paid (FR-28).
  Future<void> markPaid(BalancePayment payment, {required String buyerId, required PaymentMethod method}) async {
    final now = _now();
    await _deals.runTransaction((tx) async {
      final p = await _load(tx, payment);
      if (p.buyerId != buyerId) throw _notYours;
      if (p.status != PaymentStatus.due) {
        throw const AppException('There is nothing left to mark paid.', kind: AppErrorKind.validation);
      }
      p.markPaid(method, now);
      tx.savePayment(p);
    });
  }

  /// The seller got the balance: the deals and items are complete (FR-28).
  Future<void> confirmReceived(BalancePayment payment, {required String sellerId}) async {
    final now = _now();
    await _deals.runTransaction((tx) async {
      final p = await _load(tx, payment);
      if (p.sellerId != sellerId) throw _notYours;
      if (p.status != PaymentStatus.markedPaid) {
        throw const AppException('The buyer has not marked this paid yet.', kind: AppErrorKind.validation);
      }
      final open = <(Deal, Item)>[];
      for (final id in p.dealIds) {
        final d = await tx.deal(id);
        if (d == null || (d.status != DealStatus.checked && d.status != DealStatus.sold)) continue;
        final item = await tx.item(d.itemId);
        if (item != null) open.add((d, item));
      }
      p.confirmReceived(now);
      for (final (d, item) in open) {
        d.complete(now);
        item.markCompleted(now);
        tx
          ..saveDeal(d)
          ..saveItem(item);
      }
      tx.savePayment(p);
    });
  }

  static const AppException _notYours =
      AppException('Only the buyer or the seller can change this.', kind: AppErrorKind.permission);

  static Future<BalancePayment> _load(DealTransaction tx, BalancePayment payment) async {
    final p = await tx.payment(payment.id);
    if (p == null) throw const AppException("We couldn't find this balance.", kind: AppErrorKind.notFound);
    return p;
  }
}
