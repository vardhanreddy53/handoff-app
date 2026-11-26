import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/models/user.dart';
import '../../../services/profile_service.dart';

/// Profile setup, profile edits, and alert settings (FR-4, FR-38).
///
/// The signed-in user comes from AuthController, which updates by itself
/// after every save here, so this controller only tracks progress and errors.
class ProfileController extends ChangeNotifier {
  ProfileController(this._profiles);

  final ProfileService _profiles;

  bool _busy = false;
  AppException? _error;

  bool get busy => _busy;
  AppException? get error => _error;

  Future<bool> completeProfile({
    required String userId,
    required String name,
    String? phone,
    required bool pushEnabled,
  }) {
    return _run(
      () => _profiles.completeProfile(userId: userId, name: name, phone: phone, pushEnabled: pushEnabled),
    );
  }

  Future<bool> updateProfile({required String userId, required String name, String? phone}) {
    return _run(() => _profiles.updateProfile(userId: userId, name: name, phone: phone));
  }

  Future<bool> updateAlertSettings(String userId, NotificationPreferences prefs) {
    return _run(() => _profiles.updateAlertSettings(userId, prefs));
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    notifyListeners();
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
      notifyListeners();
    }
  }
}
