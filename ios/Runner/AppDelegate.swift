import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerMapsKeyChannel(engineBridge.pluginRegistry)
  }

  /// The Google Maps key for the map view (FR-40) comes from Dart
  /// (`--dart-define=MAPS_API_KEY=...`, lib/app/maps_setup.dart), so it is
  /// never committed. Dart sends it here before any map is shown.
  private func registerMapsKeyChannel(_ registry: FlutterPluginRegistry) {
    guard let registrar = registry.registrar(forPlugin: "HandoffMapsKey") else { return }
    let channel = FlutterMethodChannel(name: "handoff/maps", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "provideApiKey", let key = call.arguments as? String, !key.isEmpty else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(GMSServices.provideAPIKey(key))
    }
  }
}
