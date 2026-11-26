import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/handoff.dart';
import '../../../services/address_service.dart';

/// Every active handoff the user is part of, soonest move first (FR-3).
/// Updates live, so a handoff added from the address form appears right away.
class HomeController extends ChangeNotifier {
  HomeController(this._addresses, {required this.userId}) {
    _listen();
  }

  final AddressService _addresses;
  final String userId;

  StreamSubscription<List<Handoff>>? _subscription;
  List<Handoff> _handoffs = const [];
  bool _loading = true;
  AppException? _error;
  bool _disposed = false;

  List<Handoff> get handoffs => _handoffs;
  bool get loading => _loading;
  AppException? get error => _error;

  /// Starts listening again after an error (NFR-10).
  void retry() {
    _loading = true;
    _error = null;
    _notify();
    _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = _addresses.watchHandoffs(userId).listen(
      (handoffs) {
        _handoffs = handoffs;
        _loading = false;
        _error = null;
        _notify();
      },
      onError: (Object e) {
        _loading = false;
        _error = e is AppException
            ? e
            : AppException("We couldn't load your handoffs. Check your connection.",
                kind: AppErrorKind.network, cause: e);
        _notify();
      },
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
