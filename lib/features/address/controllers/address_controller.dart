import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/time_formatter.dart';
import '../../../data/models/address.dart';
import '../../../data/models/handoff.dart';
import '../../../data/models/unit.dart';
import '../../../services/address_service.dart';

/// State for the address form (wireframe 03, US-2). One per visit to the screen.
class AddressController extends ChangeNotifier {
  /// Creates the form for one visit, starting with the role the user picked.
  /// [clock] lets tests fix "now"; [debounce] is the pause in typing before a search.
  AddressController(
    this._service, {
    required this._role,
    DateTime Function()? clock,
    this.debounce = const Duration(milliseconds: 300),
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final AddressService _service;
  final DateTime Function() _now;
  /// How long to wait after the last keystroke before searching.
  final Duration debounce;

  /// Default move-out time, Boston time, until the user picks one.
  static const int defaultMoveOutHour = 12;

  HandoffRole _role;
  List<AddressPrediction> _predictions = const [];
  bool _searching = false;
  AddressSuggestion? _address;
  String _rawUnit = '';
  DateTime? _moveDay;
  int _moveHour = defaultMoveOutHour;
  int _moveMinute = 0;
  bool _busy = false;
  AppException? _error;
  JoinResult? _result;
  Timer? _debounceTimer;
  int _searchId = 0;

  /// Whether the user is moving out or moving in.
  HandoffRole get role => _role;
  /// The autocomplete rows for what the user typed so far.
  List<AddressPrediction> get predictions => _predictions;
  /// True while an address search or lookup is running.
  bool get searching => _searching;
  /// The full address the user picked, or null until they pick one.
  /// Typing in the street field again clears it.
  AddressSuggestion? get address => _address;
  /// The unit exactly as the user typed it.
  String get rawUnit => _rawUnit;

  /// The chosen move day as a calendar date (no time zone meaning).
  DateTime? get moveDay => _moveDay;
  /// The picked move-out hour (0 to 23), Boston time. Noon until the user picks one.
  int get moveHour => _moveHour;
  /// The picked move-out minute, Boston time.
  int get moveMinute => _moveMinute;
  /// True while the address is being saved.
  bool get busy => _busy;
  /// The last problem to show on the form, or null.
  AppException? get error => _error;
  /// What happened when the address was saved, with every unit at the address.
  /// Null until [submit] works.
  JoinResult? get result => _result;

  /// "Saved as Unit 2", or null while the unit is empty or invalid.
  String? get savedAs => AddressService.savedAsPreview(_rawUnit);

  /// The move as a UTC instant. Moving out uses the picked time in Boston;
  /// moving in uses noon Boston time, since only the day matters there.
  DateTime? get moveDateUtc {
    final day = _moveDay;
    if (day == null) return null;
    return _role == HandoffRole.movingOut
        ? TimeFormatter.bostonToUtc(day.year, day.month, day.day, _moveHour, _moveMinute)
        : TimeFormatter.bostonToUtc(day.year, day.month, day.day, 12);
  }

  /// Today in Boston, the earliest day the date picker allows.
  DateTime get firstAllowedDay {
    final boston = TimeFormatter.toBoston(_now());
    return DateTime(boston.year, boston.month, boston.day);
  }

  /// True when the address, a valid unit, and a move day are set, and the
  /// address is not being saved or already saved.
  bool get canSubmit => !_busy && _address != null && savedAs != null && _moveDay != null && _result == null;

  /// Switches between moving out and moving in. Does nothing once the address is saved.
  void changeRole() {
    if (_result != null) return;
    _role = _role == HandoffRole.movingOut ? HandoffRole.movingIn : HandoffRole.movingOut;
    _error = null;
    notifyListeners();
  }

  /// Called on every keystroke in the street field. Waits for a pause in typing,
  /// then searches.
  void search(String query) {
    _debounceTimer?.cancel();
    if (_address != null) {
      _address = null;
      notifyListeners();
    }
    if (query.trim().length < AddressService.minQueryLength) {
      _searchId++;
      _setPredictions(const [], searching: false);
      return;
    }
    _debounceTimer = Timer(debounce, () => _runSearch(query));
  }

  Future<void> _runSearch(String query) async {
    final id = ++_searchId;
    _searching = true;
    _error = null;
    notifyListeners();
    try {
      final results = await _service.autocomplete(query);
      if (id == _searchId) _setPredictions(results, searching: false);
    } on AppException catch (e) {
      if (id == _searchId) _fail(e);
    } catch (e) {
      if (id == _searchId) _fail(AppException(AppException.generic.message, cause: e));
    }
  }

  void _setPredictions(List<AddressPrediction> predictions, {required bool searching}) {
    _predictions = predictions;
    _searching = searching;
    notifyListeners();
  }

  void _fail(AppException e) {
    _searching = false;
    _busy = false;
    _error = e;
    notifyListeners();
  }

  /// Looks up the full address for the row the user tapped and clears the list.
  /// On failure, [error] is set.
  Future<void> selectPrediction(AddressPrediction prediction) async {
    _debounceTimer?.cancel();
    _searchId++;
    _predictions = const [];
    _searching = true;
    _error = null;
    notifyListeners();
    try {
      _address = await _service.resolve(prediction);
      _searching = false;
      notifyListeners();
    } on AppException catch (e) {
      _fail(e);
    } catch (e) {
      _fail(AppException(AppException.generic.message, cause: e));
    }
  }

  /// Stores the unit as the user types it. [savedAs] shows how it will be saved.
  void setUnit(String rawUnit) {
    _rawUnit = rawUnit;
    notifyListeners();
  }

  /// Sets the move day. Only the date is kept, not the time.
  void setMoveDay(DateTime day) {
    _moveDay = DateTime(day.year, day.month, day.day);
    notifyListeners();
  }

  /// Sets the move-out time, Boston time.
  void setMoveTime(int hour, int minute) {
    _moveHour = hour;
    _moveMinute = minute;
    notifyListeners();
  }

  /// Joins the address. Returns true on success; [result] then holds the units at the address.
  Future<bool> submit(String userId) async {
    final address = _address;
    final moveDate = moveDateUtc;
    if (!canSubmit || address == null || moveDate == null) return false;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      _result = await _service.join(
        userId: userId,
        suggestion: address,
        rawUnit: _rawUnit,
        role: _role,
        moveDate: moveDate,
      );
      return true;
    } on AppException catch (e) {
      _error = e;
      return false;
    } catch (e) {
      _error = AppException(AppException.generic.message, cause: e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Unit number shown on the form, for screen readers and summaries.
  String get unitLabel => Unit.labelFor(Unit.normalize(_rawUnit));

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }
}
