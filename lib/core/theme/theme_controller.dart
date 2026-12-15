import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Light, dark, or the phone's setting (NFR-6). The choice is kept on this
/// phone, so it stays after the app restarts. System is the default.
class ThemeController extends ChangeNotifier {
  /// Creates the controller and loads the saved choice.
  ///
  /// [load] and [save] replace the phone storage in tests.
  ThemeController({Future<String?> Function()? load, Future<void> Function(String value)? save})
      : _load = load ?? (() => SharedPreferencesAsync().getString(storageKey)),
        _save = save ?? ((v) => SharedPreferencesAsync().setString(storageKey, v)) {
    _restore();
  }

  /// The key the choice is saved under on the phone.
  static const String storageKey = 'appearance';

  final Future<String?> Function() _load;
  final Future<void> Function(String value) _save;
  ThemeMode _mode = ThemeMode.system;
  bool _disposed = false;

  /// The theme the user picked. The app uses it right away.
  ThemeMode get mode => _mode;

  /// "System", "Light", or "Dark", as shown in Profile.
  static String label(ThemeMode mode) => switch (mode) {
        ThemeMode.system => 'System',
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
      };

  Future<void> _restore() async {
    try {
      final saved = await _load();
      final mode = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
      if (mode != null && mode != _mode && !_disposed) {
        _mode = mode;
        notifyListeners();
      }
    } catch (_) {
      // Unreadable storage: keep following the phone.
    }
  }

  /// Applies [mode] right away and remembers it.
  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      await _save(mode.name);
    } catch (_) {
      // It still applies now; it just won't be remembered.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
