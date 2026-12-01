import Flutter
import AVFoundation
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var orderAlertPlayer: AVAudioPlayer?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let apiKey = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String,
       !apiKey.isEmpty,
       !apiKey.hasPrefix("$(") {
      GMSServices.provideAPIKey(apiKey)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "urban_tanker/order_alert",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "play" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let data = call.arguments as? FlutterStandardTypedData, !data.data.isEmpty else {
        result(FlutterError(code: "invalid_audio", message: "The order alert audio was empty.", details: nil))
        return
      }
      do {
        let player = try AVAudioPlayer(data: data.data)
        self?.orderAlertPlayer = player
        guard player.prepareToPlay(), player.play() else {
          result(FlutterError(code: "playback_failed", message: "Could not play the order alert.", details: nil))
          return
        }
        result(nil)
      } catch {
        result(FlutterError(code: "playback_failed", message: error.localizedDescription, details: nil))
      }
    }
  }
}
