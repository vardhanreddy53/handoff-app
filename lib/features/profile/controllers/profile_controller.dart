import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../../services/profile_service.dart';

/// Profile setup and profile edits (FR-4, FR-38).
///
/// The signed-in user comes from AuthController, which updates by itself
/// after every save here, so this controller only tracks progress and errors.
class ProfileController extends ChangeNotifier {
  /// Creates the controller.
  ProfileController(this._profiles);

  final ProfileService _profiles;

  bool _busy = false;
  AppException? _error;

  /// True while a save is running.
  bool get busy => _busy;
  /// What went wrong with the last save, or null.
  AppException? get error => _error;

  /// Saves the name and optional phone during first-time profile setup (FR-4).
  /// Returns false and sets [error] if it couldn't.
  Future<bool> completeProfile({required String userId, required String name, String? phone}) {
    return _run(() => _profiles.completeProfile(userId: userId, name: name, phone: phone));
  }

  /// Saves changes to the user's name and phone (FR-4).
  /// Returns false and sets [error] if it couldn't.
  Future<bool> updateProfile({required String userId, required String name, String? phone}) {
    return _run(() => _profiles.updateProfile(userId: userId, name: name, phone: phone));
  }

  /// Clears [error], for example after it has been shown.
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
