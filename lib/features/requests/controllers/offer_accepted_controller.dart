import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/deal.dart';
import '../../../services/deal_service.dart';

/// State for the buyer's page after the seller accepts (FR-20): the deadline,
/// confirming a $0 advance, passing, and cancelling (FR-42).
class OfferAcceptedController extends ChangeNotifier {
  /// Starts watching the deal with [dealId] for the user [userId].
  OfferAcceptedController(this._deals, {required this.dealId, required this.userId}) {
    _subscription = _deals.watchDeal(dealId).listen(_onDeal, onError: (Object e) {
      _loading = false;
      _error = e is AppException
          ? e
          : AppException("We couldn't load this deal. Check your connection.", kind: AppErrorKind.network, cause: e);
      _notify();
    });
  }

  final DealService _deals;
  /// The deal being shown.
  final String dealId;
  /// The signed-in user.
  final String userId;

  late final StreamSubscription<Deal?> _subscription;
  Deal? _deal;
  bool _loading = true;
  bool _busy = false;
  bool _timeoutTried = false;
  AppException? _error;
  bool _disposed = false;

  /// The latest copy of the deal, or null before it loads.
  Deal? get deal => _deal;
  /// True until the deal first loads.
  bool get loading => _loading;
  /// True while an action is being sent.
  bool get busy => _busy;
  /// What went wrong with the last action or with loading, or null.
  AppException? get error => _error;
  /// The current time, from the deal service.
  DateTime now() => _deals.now();

  /// Whether the signed-in user is the buyer in this deal.
  bool get isBuyer => _deal?.buyerId == userId;

  /// The buyer can still confirm or pass.
  bool get windowOpen => _deal?.isWindowOpen(now()) ?? false;

  void _onDeal(Deal? deal) {
    _loading = false;
    _deal = deal;
    if (deal == null) {
      _error ??= const AppException("We couldn't find this deal.", kind: AppErrorKind.notFound);
    }
    _notify();
    if (deal != null && deal.isOverdue(now()) && !_timeoutTried) {
      _timeoutTried = true;
      unawaited(_run(() => _deals.timeOutIfOverdue(deal, userId: userId)));
    }
  }

  /// Confirms a $0 advance: sold right away (FR-20, FR-21).
  Future<bool> confirm() => _withDeal((d) => _deals.confirmZeroAdvance(d, buyerId: userId));

  /// "Pass on this item" (FR-20).
  Future<bool> pass() => _withDeal((d) => _deals.pass(d, buyerId: userId));

  /// Cancels the deal (FR-42).
  Future<bool> cancel(String? reason) => _withDeal((d) => _deals.cancel(d, userId: userId, reason: reason));

  Future<bool> _withDeal(Future<void> Function(Deal deal) action) {
    final d = _deal;
    if (d == null) return Future.value(false);
    return _run(() => action(d));
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    _notify();
    try {
      await action();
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
