import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/browse_sort.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/item.dart';
import '../../../services/browse_service.dart';
import '../../../services/profile_service.dart';

/// State for Browse (wireframe 05): which address, the live items there, the
/// search, unit, and sort choices (FR-13, FR-17, FR-41), and whether the list
/// or the map is showing (FR-40).
class BrowseController extends ChangeNotifier {
  /// Starts loading the addresses [userId] is moving into. [savedSort] is the
  /// sort saved on the user's profile, or null for the default.
  BrowseController(
    this._browse,
    this._profiles, {
    required this.userId,
    BrowseSort? savedSort,
  })  : _sort = savedSort ?? BrowseSort.standard,
        _rememberSort = savedSort != null {
    _listenToHandoffs();
  }

  final BrowseService _browse;
  final ProfileService _profiles;
  /// The signed-in user who is browsing.
  final String userId;

  StreamSubscription<List<Handoff>>? _handoffSub;
  StreamSubscription<List<Item>>? _itemSub;
  bool _disposed = false;

  List<Handoff> _handoffs = const [];
  Handoff? _handoff;
  List<Item> _all = const [];
  bool _loadingHandoffs = true;
  bool _loadingItems = false;
  AppException? _error;

  String _keyword = '';
  String? _unitId;
  BrowseSort _sort;
  bool _rememberSort;
  bool _showMap = false;

  /// Every address the user is moving into. Browse shows one at a time.
  List<Handoff> get handoffs => _handoffs;
  /// The address being browsed, or null when there is none.
  Handoff? get handoff => _handoff;
  /// True while the addresses or the items are loading.
  bool get loading => _loadingHandoffs || _loadingItems;
  /// Why the items couldn't load, or null. [retry] tries again.
  AppException? get error => _error;

  /// True when the user isn't moving in anywhere yet, so there's nothing to browse.
  bool get needsAddress => !_loadingHandoffs && _handoffs.isEmpty;

  /// The search text the list is filtered by.
  String get keyword => _keyword;
  /// The unit the list is narrowed to, or null for every unit.
  String? get unitId => _unitId;
  /// The current sort field and direction.
  BrowseSort get sort => _sort;
  /// Whether the current sort is saved on the user's profile (FR-17).
  bool get rememberSort => _rememberSort;

  /// The items shown, after filtering and sorting.
  List<Item> get items {
    final handoff = _handoff;
    if (handoff == null) return const [];
    return BrowseService.apply(
      _all,
      BrowseQuery(addressId: handoff.addressId, unitId: _unitId, keyword: _keyword, sort: _sort),
      userId: userId,
      now: _browse.now(),
    );
  }

  /// Unit chips: the user's own unit, then every unit with items.
  List<BrowseUnit> get units {
    final handoff = _handoff;
    if (handoff == null) return const [];
    return BrowseService.unitsFor(_all, handoff, userId: userId, now: _browse.now());
  }

  /// The map instead of the list (FR-40).
  bool get showMap => _showMap;

  /// How many items each unit has listed, own unit first (FR-40). Ignores the
  /// search and unit filter, so the map always shows the whole building.
  List<({BrowseUnit unit, int count})> get unitCounts {
    final handoff = _handoff;
    if (handoff == null) return const [];
    final now = _browse.now();
    final listed = BrowseService.apply(
      _all,
      BrowseQuery(addressId: handoff.addressId, keyword: '', sort: _sort),
      userId: userId,
      now: now,
    );
    return [
      for (final unit in BrowseService.unitsFor(_all, handoff, userId: userId, now: now))
        (unit: unit, count: listed.where((i) => i.unitId == unit.unitId).length),
    ];
  }

  /// Shows the map when [showMap] is true, or the list when false (FR-40).
  void setShowMap(bool showMap) {
    if (showMap == _showMap) return;
    _showMap = showMap;
    _notify();
  }

  /// From the map: the list, narrowed to one unit.
  void showUnitInList(String unitId) {
    _unitId = unitId;
    _showMap = false;
    _notify();
  }

  /// Whether [item] is in the unit the user is moving into, so it stays in their room.
  bool isOwnUnit(Item item) => item.unitId == _handoff?.unitId;

  /// Filters the list by [keyword].
  void search(String keyword) {
    _keyword = keyword;
    _notify();
  }

  /// Shows one unit, or every unit when [unitId] is null.
  void filterUnit(String? unitId) {
    _unitId = unitId;
    _notify();
  }

  /// Switches to another address the user is moving into.
  void selectHandoff(Handoff handoff) {
    if (handoff.id == _handoff?.id) return;
    _handoff = handoff;
    _unitId = null;
    _listenToItems();
  }

  /// Applies a sort, and remembers or forgets it on the user's profile (FR-17).
  /// Saving runs in the background; a failure only means it isn't remembered.
  Future<void> changeSort(BrowseSort sort, {required bool remember}) async {
    final changedMemory = remember != _rememberSort || (remember && sort != _sort);
    _sort = sort;
    _rememberSort = remember;
    _notify();
    if (!changedMemory) return;
    try {
      await _profiles.saveBrowseSort(userId, remember ? sort : null);
    } catch (_) {
      // Not remembering the sort isn't worth interrupting the user for.
    }
  }

  /// Clears the error and loads the addresses and items again.
  void retry() {
    _error = null;
    _loadingHandoffs = true;
    _notify();
    _listenToHandoffs();
  }

  void _listenToHandoffs() {
    _handoffSub?.cancel();
    _handoffSub = _browse.watchMovingIn(userId).listen(
      (handoffs) {
        _handoffs = handoffs;
        _loadingHandoffs = false;
        final current = _handoff == null ? null : handoffs.where((h) => h.id == _handoff!.id).firstOrNull;
        if (current == null) {
          _handoff = handoffs.firstOrNull;
          _unitId = null;
          _listenToItems();
        } else {
          _handoff = current;
          _notify();
        }
      },
      onError: _onError,
    );
  }

  void _listenToItems() {
    _itemSub?.cancel();
    _all = const [];
    final handoff = _handoff;
    if (handoff == null) {
      _loadingItems = false;
      _notify();
      return;
    }
    _loadingItems = true;
    _notify();
    _itemSub = _browse.watchAvailable(handoff.addressId).listen(
      (items) {
        _all = items;
        _loadingItems = false;
        _error = null;
        _notify();
      },
      onError: _onError,
    );
  }

  void _onError(Object e) {
    _loadingHandoffs = false;
    _loadingItems = false;
    _error = e is AppException
        ? e
        : AppException("We couldn't load items. Check your connection.", kind: AppErrorKind.network, cause: e);
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _handoffSub?.cancel();
    _itemSub?.cancel();
    super.dispose();
  }
}
