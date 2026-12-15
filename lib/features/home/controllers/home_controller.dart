import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/handoff.dart';
import '../../../services/address_service.dart';
import '../../../services/handoff_service.dart';

/// Every active handoff the user is part of, soonest move first (FR-3).
/// Updates live, so a handoff added from the address form appears right away.
///
/// A user has one move-out and one move-in at most, so Home turns off the
/// start button for a role they already have, and lets them delete a move.
class HomeController extends ChangeNotifier {
  /// Creates the list for [userId] and watches their handoffs live.
  HomeController(this._addresses, {required this._handoffService, required this.userId}) {
    _listen();
  }

  final AddressService _addresses;
  final HandoffService _handoffService;
  /// The signed-in user.
  final String userId;

  StreamSubscription<List<Handoff>>? _subscription;
  List<Handoff> _handoffs = const [];
  bool _loading = true;
  AppException? _error;
  bool _disposed = false;

  /// The user's active handoffs, soonest move first.
  List<Handoff> get handoffs => _handoffs;
  /// True until the handoffs first load.
  bool get loading => _loading;
  /// The problem loading the handoffs, or null.
  AppException? get error => _error;

  String? _deletingId;

  /// The move being deleted right now, so its card can show progress.
  String? get deletingId => _deletingId;

  /// The user's move in [role], if they have one. Its start button is off.
  Handoff? activeFor(HandoffRole role) => _handoffs.where((h) => h.role == role).firstOrNull;

  /// Deletes a move (see HandoffService). Returns null when it worked, or the
  /// message to show when it didn't.
  Future<String?> delete(Handoff handoff) async {
    if (_deletingId != null) return null;
    _deletingId = handoff.id;
    _notify();
    try {
      await _handoffService.delete(handoff, userId: userId);
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return "We couldn't delete that move. Check your connection and try again.";
    } finally {
      _deletingId = null;
      _notify();
    }
  }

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
