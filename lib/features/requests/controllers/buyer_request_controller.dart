import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/item.dart';
import '../../../data/models/request.dart';
import '../../../services/request_service.dart';

/// The buyer's own request on one item, shown on the item page: send it,
/// answer a counter, or withdraw it (FR-15, FR-16).
class BuyerRequestController extends ChangeNotifier {
  /// Starts watching the request [buyerId] has on the item [itemId].
  BuyerRequestController(this._service, {required this.itemId, required this.buyerId, required this.buyerName}) {
    _subscription = _service.watchMine(itemId, buyerId).listen(
      (request) {
        _request = request;
        _loading = false;
        _notify();
      },
      onError: (Object _) {
        // The item page still works; the buttons just start from "no request".
        _loading = false;
        _notify();
      },
    );
  }

  final RequestService _service;
  /// The item the request is for.
  final String itemId;
  /// The signed-in buyer.
  final String buyerId;
  /// The buyer's name, which the seller sees on the request.
  final String buyerName;

  late final StreamSubscription<Request?> _subscription;
  Request? _request;
  bool _loading = true;
  bool _busy = false;
  AppException? _error;
  bool _disposed = false;

  /// The buyer's live request on this item, or null if they haven't sent one.
  Request? get request => _request;
  /// True until the request first loads.
  bool get loading => _loading;
  /// True while an action is being sent.
  bool get busy => _busy;
  /// What went wrong with the last action, or null.
  AppException? get error => _error;

  /// Whether the buyer can send a request: nothing is loading or busy, and
  /// they have no request on this item yet.
  bool get canSend => !_loading && !_busy && _request == null;

  /// Sends a request to buy [item] at its price, or an offer of [offerCents]
  /// (FR-15). Returns false and sets [error] if it couldn't.
  Future<bool> send(Item item, {required RequestType type, int? offerCents, String? message}) =>
      _run(() async {
        _request = await _service.sendRequest(
          item: item,
          buyerId: buyerId,
          buyerName: buyerName,
          type: type,
          offerCents: offerCents,
          message: message,
        );
      });

  /// Takes the seller's counter price. Returns false if it couldn't.
  Future<bool> acceptCounter() => _withRequest((r) => _service.acceptCounter(r, buyerId: buyerId));

  /// Answers a counter with a new price of [amountCents] and an optional
  /// [message]. Returns false if it couldn't.
  Future<bool> reoffer(int amountCents, String? message) =>
      _withRequest((r) => _service.reoffer(r, buyerId: buyerId, amountCents: amountCents, message: message));

  /// Takes the request back. Returns false if it couldn't.
  Future<bool> withdraw() => _withRequest((r) => _service.withdraw(r, buyerId: buyerId));

  /// Clears [error], for example after it has been shown.
  void clearError() {
    _error = null;
    _notify();
  }

  Future<bool> _withRequest(Future<void> Function(Request request) action) {
    final request = _request;
    if (request == null) return Future.value(false);
    return _run(() => action(request));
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
