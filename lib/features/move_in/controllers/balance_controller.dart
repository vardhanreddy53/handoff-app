import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/balance_payment.dart';
import '../../../services/payment_service.dart';

/// The buyer's balances after the move-in check: pick how each was paid and
/// mark it paid (FR-28). Recorded only; no money moves through the app.
class BalanceController extends ChangeNotifier {
  /// Creates the state for the buyer's move-in [buyerHandoffId] and watches
  /// its balances live.
  BalanceController(this._service, {required this.buyerId, required this.buyerHandoffId}) {
    _sub = _service.watchForBuyerHandoff(buyerId, buyerHandoffId).listen((list) {
      _payments = list;
      _loading = false;
      _notify();
    }, onError: _fail);
  }

  final PaymentService _service;
  /// The buyer, who is the signed-in user.
  final String buyerId;
  /// The buyer's moving-in handoff the balances belong to.
  final String buyerHandoffId;

  late final StreamSubscription<List<BalancePayment>> _sub;
  List<BalancePayment> _payments = const [];
  final Map<String, PaymentMethod> _methods = {};
  bool _loading = true;
  String? _busyId;
  AppException? _error;
  bool _disposed = false;

  /// One balance for each seller.
  List<BalancePayment> get payments => _payments;
  /// True until the balances first load.
  bool get loading => _loading;
  /// The last problem to show, or null.
  AppException? get error => _error;
  /// True while [p] is being marked paid.
  bool isBusy(BalancePayment p) => _busyId == p.id;

  /// Still to pay: balances not yet marked paid.
  int get dueCents => _payments.where((p) => p.status == PaymentStatus.due).fold(0, (sum, p) => sum + p.amountCents);

  /// Every seller confirmed, or had nothing to pay: the handoff is done.
  bool get allSettled => _payments.isNotEmpty && _payments.every((p) => p.isSettled);

  /// How the buyer says they paid [p], or null until they pick.
  PaymentMethod? methodFor(BalancePayment p) => _methods[p.id];

  /// Picks how the buyer paid [p]. This only records it; no app opens.
  void chooseMethod(BalancePayment p, PaymentMethod method) {
    _methods[p.id] = method;
    _error = null;
    _notify();
  }

  /// "I've paid $30" (FR-28).
  Future<bool> markPaid(BalancePayment p) async {
    final method = _methods[p.id];
    if (method == null || _busyId != null) return false;
    _busyId = p.id;
    _error = null;
    _notify();
    try {
      await _service.markPaid(p, buyerId: buyerId, method: method);
      return true;
    } on AppException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      return false;
    } finally {
      _busyId = null;
      _notify();
    }
  }

  void _fail(Object e) {
    _loading = false;
    _error = e is AppException
        ? e
        : AppException("We couldn't load your balances. Check your connection.", kind: AppErrorKind.network, cause: e);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}

/// The seller's side of one balance: confirm the buyer's payment, which
/// completes those deals (FR-28).
class ConfirmBalanceController extends ChangeNotifier {
  /// Creates the state for the balance [paymentId] and watches it live.
  ConfirmBalanceController(this._service, {required this.paymentId, required this.sellerId}) {
    _sub = _service.watchPayment(paymentId).listen((p) {
      _payment = p;
      _loading = false;
      if (p == null) _error ??= const AppException("We couldn't find this balance.", kind: AppErrorKind.notFound);
      _notify();
    }, onError: (Object e) {
      _loading = false;
      _error = AppException("We couldn't load this balance. Check your connection.", kind: AppErrorKind.network, cause: e);
      _notify();
    });
  }

  final PaymentService _service;
  /// The balance the seller is looking at.
  final String paymentId;
  /// The seller, who is the signed-in user.
  final String sellerId;

  late final StreamSubscription<BalancePayment?> _sub;
  BalancePayment? _payment;
  bool _loading = true;
  bool _busy = false;
  AppException? _error;
  bool _disposed = false;

  /// The live balance, or null while loading or if it can't be found.
  BalancePayment? get payment => _payment;
  /// True until the balance first loads.
  bool get loading => _loading;
  /// True while the confirmation is being saved.
  bool get busy => _busy;
  /// The last problem to show, or null.
  AppException? get error => _error;

  /// True when the buyer marked it paid, this user is its seller, and
  /// nothing is being saved.
  bool get canConfirm => _payment?.status == PaymentStatus.markedPaid && _payment?.sellerId == sellerId && !_busy;

  /// "Yes, I got it": confirms the buyer paid, which completes those deals
  /// (FR-28). Returns true on success; on failure, [error] is set.
  Future<bool> confirm() async {
    final p = _payment;
    if (p == null || !canConfirm) return false;
    _busy = true;
    _error = null;
    _notify();
    try {
      await _service.confirmReceived(p, sellerId: sellerId);
      return true;
    } on AppException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}
