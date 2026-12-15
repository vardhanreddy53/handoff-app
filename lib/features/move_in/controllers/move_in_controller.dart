import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/balance_payment.dart';
import '../../../data/models/move_in_check.dart';
import '../../../data/repositories/photo_picker.dart';
import '../../../services/move_in_service.dart';

/// State for the move-in check (FR-26). Answers are kept here and saved as
/// the buyer goes, so nothing is lost if the app closes or a save fails
/// (NFR-10). Notes save shortly after the buyer stops typing.
class MoveInController extends ChangeNotifier {
  /// Creates the state for the move-in check of [buyerHandoffId] and opens it.
  /// Opening starts the check, or continues it with any newly sold items.
  MoveInController(
    this._service,
    this._picker, {
    required this.buyerHandoffId,
    required this.buyerId,
    required this.buyerName,
    this.noteDelay = const Duration(milliseconds: 800),
  }) {
    _start();
  }

  final MoveInService _service;
  final PhotoPicker _picker;
  /// The buyer's moving-in handoff being checked.
  final String buyerHandoffId;
  /// The buyer, who is the signed-in user.
  final String buyerId;
  /// The buyer's name, shown to sellers on their balances.
  final String buyerName;
  /// How long to wait after the last keystroke before saving a note.
  final Duration noteDelay;

  MoveInCheck? _check;
  bool _loading = true;
  bool _busy = false;
  AppException? _error;
  List<BalancePayment> _payments = const [];
  Timer? _noteTimer;
  bool _disposed = false;

  /// The check with the buyer's answers, or null while loading or if it failed to open.
  MoveInCheck? get check => _check;
  /// True until the check first opens.
  bool get loading => _loading;
  /// True while a photo is being added or the check is being confirmed.
  bool get busy => _busy;
  /// The last problem to show, or null. If a save fails, the answers stay on
  /// screen and the next change saves them again.
  AppException? get error => _error;

  /// The balances created when the check was confirmed.
  List<BalancePayment> get payments => _payments;

  /// True once the buyer confirmed the check. Answers can't change after that.
  bool get isConfirmed => _check?.isConfirmed ?? false;
  /// How many items the buyer has fully answered.
  int get answered => _check?.answeredCount ?? 0;
  /// How many items are in the check.
  int get total => _check?.entries.length ?? 0;
  /// True when every item is answered and nothing is being saved.
  bool get canConfirm => (_check?.isReadyToConfirm() ?? false) && !_busy;

  Future<void> _start() async {
    try {
      _check = await _service.start(buyerId: buyerId, buyerHandoffId: buyerHandoffId);
    } on AppException catch (e) {
      _error = e;
    } catch (e) {
      _error = AppException("We couldn't open your move-in check. Check your connection.",
          kind: AppErrorKind.network, cause: e);
    }
    _loading = false;
    _notify();
  }

  /// "Here" or "Missing". Changing it clears the photo answer.
  void setPresent(String dealId, bool present) => _change(dealId, (e) {
        e.present = present;
        if (!present) e.matchesPhotos = null;
      });

  /// "Matches photos" or "Doesn't match".
  void setMatches(String dealId, bool matches) => _change(dealId, (e) => e.matchesPhotos = matches);

  /// What doesn't match. Saved after a short pause.
  void setNote(String dealId, String note) => _change(dealId, (e) => e.note = note, saveNow: false);

  /// Adds the buyer's own photo next to the seller's.
  Future<void> addPhoto(String dealId, PhotoSource source) async {
    final check = _check;
    if (check == null || _busy) return;
    await _run(() async {
      final picked = await _picker.pick(source);
      if (picked.isEmpty) return;
      _check = await _service.addPhoto(check, dealId, picked.first, buyerId: buyerId);
    });
  }

  /// Confirms the check and creates each seller's balance (FR-26, FR-28).
  Future<bool> confirm() async {
    final check = _check;
    if (check == null || !canConfirm) return false;
    _noteTimer?.cancel();
    return _run(() async {
      _payments = await _service.confirm(check, buyerId: buyerId, buyerName: buyerName);
    });
  }

  void _change(String dealId, void Function(MoveInEntry e) change, {bool saveNow = true}) {
    final entry = _check?.entryFor(dealId);
    if (entry == null || isConfirmed) return;
    change(entry);
    _error = null;
    _notify();
    _noteTimer?.cancel();
    if (saveNow) {
      unawaited(_save());
    } else {
      _noteTimer = Timer(noteDelay, () => unawaited(_save()));
    }
  }

  Future<void> _save() async {
    final check = _check;
    if (check == null || check.isConfirmed) return;
    try {
      await _service.saveProgress(check, buyerId: buyerId);
    } on AppException catch (e) {
      _error = e;
      _notify();
    } catch (e) {
      // The answers stay on screen; the next change or the confirm saves them.
      _error = AppException("Your answers aren't saved yet. Check your connection.", kind: AppErrorKind.network, cause: e);
      _notify();
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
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
    _noteTimer?.cancel();
    super.dispose();
  }
}
