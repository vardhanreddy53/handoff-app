import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The Google Maps key for the map view (FR-40). It is the same
/// `--dart-define=MAPS_API_KEY=...` that address search uses, so it is never
/// committed. Android reads it at build time (android/app/build.gradle.kts);
/// iOS gets it from [initMaps].
const String _mapsApiKey = String.fromEnvironment('MAPS_API_KEY');

const MethodChannel _channel = MethodChannel('handoff/maps');

bool _ready = false;

/// Whether a real map can be shown. Without a key, Browse's map view shows
/// everything but the map itself, instead of crashing the Maps SDK.
bool get mapsReady => _ready;

/// Hands the key to the Maps SDK on iOS. Call once, before the app starts.
Future<void> initMaps() async {
  if (_mapsApiKey.isEmpty || kIsWeb) {
    debugPrint('MAPS_API_KEY is not set. The map view shows no map.');
    return;
  }
  if (defaultTargetPlatform != TargetPlatform.iOS) {
    _ready = defaultTargetPlatform == TargetPlatform.android;
    return;
  }
  try {
    _ready = await _channel.invokeMethod<bool>('provideApiKey', _mapsApiKey) ?? false;
  } on PlatformException catch (e) {
    debugPrint('Google Maps could not start: ${e.message}');
  }
}
