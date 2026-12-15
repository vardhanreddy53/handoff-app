import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/balance_payment.dart';
import '../../../data/models/deal.dart';
import '../../../services/deal_service.dart';

/// State for the advance (FR-21): the buyer sends it (wireframe 08) or asks
/// for a different amount; the seller changes it, confirms it, or says it
/// didn't arrive. Handoff only records these steps (FR-22).
class AdvanceController extends ChangeNotifier {
  /// Creates the state for the deal [dealId] and watches the deal live.
  /// [userId] is the signed-in user, the buyer or the seller.
  AdvanceController(this._deals, {required this.dealId, required this.userId}) {
    _subscription = _deals.watchDeal(dealId).listen(_onDeal, onError: (Object e) {
      _loading = false;
      _error = e is AppException
          ? e
          : AppException("We couldn't load this deal. Check your connection.", kind: AppErrorKind.network, cause: e);
      _notify();
    });
  }

  final DealService _deals;
  /// The deal this advance belongs to.
  final String dealId;
  /// The signed-in user, either the buyer or the seller of the deal.
  final String userId;

  late final StreamSubscription<Deal?> _subscription;
  Deal? _deal;
  PaymentMethod? _method;
  bool _loading = true;
  bool _busy = false;
  AppException? _error;
  bool _disposed = false;

  /// The live deal, or null while loading or if it can't be found.
  Deal? get deal => _deal;
  /// True until the deal loads or fails to load.
  bool get loading => _loading;
  /// True while an action on the advance is being saved.
  bool get busy => _busy;
  /// The last problem to show, or null.
  AppException? get error => _error;
  /// The current time, from the same clock the deal rules use.
  DateTime now() => _deals.now();

  /// True when the signed-in user is the buyer on this deal.
  bool get isBuyer => _deal?.buyerId == userId;
  /// True when the signed-in user is the seller on this deal.
  bool get isSeller => _deal?.sellerId == userId;

  /// How the buyer says they paid. Starts from what they picked last time.
  PaymentMethod? get method => _method;

  /// The buyer can mark it sent: before the deadline, or again after "Not received".
  bool get canMarkSent {
    final d = _deal;
    if (d == null || !isBuyer || _busy || d.advance.isZero()) return false;
    return d.isWindowOpen(now()) || d.needsResend;
  }

  /// The amount can still change: the advance isn't sent and the deadline hasn't passed.
  bool get canChangeAmount => (_deal?.isWindowOpen(now()) ?? false) && !_busy;

  void _onDeal(Deal? deal) {
    _loading = false;
    _deal = deal;
    _method ??= deal?.advance.method;
    if (deal == null) {
      _error ??= const AppException("We couldn't find this deal.", kind: AppErrorKind.notFound);
    }
    _notify();
  }

  /// Picks how the buyer paid, such as Venmo or Zelle. This only records it.
  void chooseMethod(PaymentMethod method) {
    _method = method;
    _error = null;
    _notify();
  }

  /// "I've sent $10" (FR-21).
  Future<bool> markSent() {
    final method = _method;
    if (method == null) return Future.value(false);
    return _withDeal((d) => _deals.markAdvanceSent(d, buyerId: userId, method: method));
  }

  /// The buyer asks for a different amount.
  Future<bool> requestChange(int amountCents, String? note) =>
      _withDeal((d) => _deals.requestAdvanceChange(d, buyerId: userId, amountCents: amountCents, note: note));

  /// The seller sets the amount, which answers any change request.
  Future<bool> updateAdvance(int amountCents) =>
      _withDeal((d) => _deals.updateAdvance(d, sellerId: userId, amountCents: amountCents));

  /// The seller keeps the amount they asked for.
  Future<bool> keepAdvance() => _withDeal((d) => _deals.declineAdvanceChange(d, sellerId: userId));

  /// The seller got it: sold.
  Future<bool> confirmReceived() => _withDeal((d) => _deals.confirmAdvance(d, sellerId: userId));

  /// The seller didn't find it; the buyer is asked to send again.
  Future<bool> notReceived() => _withDeal((d) => _deals.markAdvanceNotReceived(d, sellerId: userId));

  /// "Pass on this item" (FR-20).
  Future<bool> pass() => _withDeal((d) => _deals.pass(d, buyerId: userId));

  Future<bool> _withDeal(Future<void> Function(Deal deal) action) async {
    final d = _deal;
    if (d == null || _busy) return false;
    _busy = true;
    _error = null;
    _notify();
    try {
      await action(d);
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
    _subscription.cancel();
    super.dispose();
  }
}
