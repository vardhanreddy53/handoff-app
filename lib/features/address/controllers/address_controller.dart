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
  AddressController(
    this._service, {
    required this._role,
    DateTime Function()? clock,
    this.debounce = const Duration(milliseconds: 300),
  }) : _now = clock ?? (() => DateTime.now().toUtc());

  final AddressService _service;
  final DateTime Function() _now;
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

  HandoffRole get role => _role;
  List<AddressPrediction> get predictions => _predictions;
  bool get searching => _searching;
  AddressSuggestion? get address => _address;
  String get rawUnit => _rawUnit;

  /// The chosen move day as a calendar date (no time zone meaning).
  DateTime? get moveDay => _moveDay;
  int get moveHour => _moveHour;
  int get moveMinute => _moveMinute;
  bool get busy => _busy;
  AppException? get error => _error;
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

  bool get canSubmit => !_busy && _address != null && savedAs != null && _moveDay != null && _result == null;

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

  void setUnit(String rawUnit) {
    _rawUnit = rawUnit;
    notifyListeners();
  }

  void setMoveDay(DateTime day) {
    _moveDay = DateTime(day.year, day.month, day.day);
    notifyListeners();
  }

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
