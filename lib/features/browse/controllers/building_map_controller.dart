import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/address.dart';
import '../../../services/maps_service.dart';

/// The building shown on Browse's map (FR-40): its address and coordinates,
/// the distance to campus, and opening directions.
class BuildingMapController extends ChangeNotifier {
  BuildingMapController(this._maps, {required this.addressId}) {
    _load();
  }

  final MapsService _maps;
  final String addressId;
  bool _disposed = false;

  Address? _address;
  bool _loading = true;
  AppException? _error;

  Address? get address => _address;
  bool get loading => _loading;
  AppException? get error => _error;

  /// Miles from Northeastern's Boston campus, once the address has loaded.
  double? get distanceMiles {
    final a = _address;
    return a == null ? null : MapsService.distanceToCampusMiles(a.latitude, a.longitude);
  }

  /// Whether the address has real coordinates. Older or sample data may not.
  bool get hasLocation {
    final a = _address;
    return a != null && !(a.latitude == 0 && a.longitude == 0);
  }

  Future<void> _load() async {
    try {
      _address = await _maps.address(addressId);
      _error = _address == null
          ? const AppException("We couldn't find this building on the map.", kind: AppErrorKind.notFound)
          : null;
    } catch (e) {
      _error = AppException("We couldn't load the map. Check your connection.", kind: AppErrorKind.network, cause: e);
    }
    _loading = false;
    _notify();
  }

  void retry() {
    _loading = true;
    _error = null;
    _notify();
    _load();
  }

  /// Opens directions in the phone's maps app. Returns why it couldn't, or null.
  Future<String?> openDirections() async {
    final a = _address;
    if (a == null) return null;
    try {
      await _maps.openDirections(a);
      return null;
    } on AppException catch (e) {
      return e.message;
    }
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
