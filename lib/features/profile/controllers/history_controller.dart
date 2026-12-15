import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/history_entry.dart';
import '../../../services/history_service.dart';

/// Which items History shows (wireframe 15). Sold includes items that expired unsold.
enum HistoryFilter { all, bought, sold }

/// State for History (FR-39): past handoffs, the totals, and the filter.
class HistoryController extends ChangeNotifier {
  /// Starts loading the past handoffs of [userId].
  HistoryController(this._service, {required this.userId}) {
    load();
  }

  final HistoryService _service;
  /// The signed-in user whose history is shown.
  final String userId;

  List<PastHandoff> _past = const [];
  HistoryFilter _filter = HistoryFilter.all;
  bool _loading = true;
  AppException? _error;
  bool _disposed = false;

  /// True while the history is loading.
  bool get loading => _loading;
  /// Why the history couldn't load, or null. [load] tries again.
  AppException? get error => _error;
  /// Which items are shown: all, bought, or sold.
  HistoryFilter get filter => _filter;
  /// Totals for every past handoff, ignoring the filter.
  HistorySummary get summary => HistorySummary.of(_past);
  /// True when the user has no past handoffs.
  bool get isEmpty => _past.isEmpty;

  /// Past handoffs with only the items the filter shows. "All" keeps every
  /// handoff, even one with nothing bought or sold.
  List<PastHandoff> get visible {
    if (_filter == HistoryFilter.all) return _past;
    final keep = _filter == HistoryFilter.bought
        ? (HistoryEntry e) => e.outcome == HistoryOutcome.bought
        : (HistoryEntry e) => e.outcome != HistoryOutcome.bought;
    return [
      for (final p in _past)
        if (p.entries.any(keep)) PastHandoff(handoff: p.handoff, entries: p.entries.where(keep).toList()),
    ];
  }

  /// Shows only the items that match [filter].
  void setFilter(HistoryFilter filter) {
    _filter = filter;
    _notify();
  }

  /// Loads the past handoffs. On failure, [error] says why.
  Future<void> load() async {
    _loading = true;
    _error = null;
    _notify();
    try {
      _past = await _service.listPastHandoffs(userId);
    } on AppException catch (e) {
      _error = e;
    } catch (e) {
      _error = AppException("We couldn't load your history. Check your connection.", kind: AppErrorKind.network, cause: e);
    }
    _loading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
