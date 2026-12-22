import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var channel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let ch = FlutterMethodChannel(
      name: "tpenglishglance/native",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    ch.setMethodCallHandler { call, result in
      switch call.method {
      case "syncDeck":
        guard let json = call.arguments as? String, let url = GlanceDeck.url else {
          // Thiếu App Group trong provisioning profile: app vẫn chạy, chỉ widget không có dữ liệu.
          NSLog("TPEnglishGlance: App Group chưa sẵn sàng")
          result(nil)
          return
        }
        do {
          // Widget phải đọc được khi máy đang khóa.
          try Data(json.utf8).write(
            to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
          WidgetCenter.shared.reloadAllTimelines()
          result(nil)
        } catch {
          result(FlutterError(code: "write", message: error.localizedDescription, details: nil))
        }
      case "speak":
        let a = call.arguments as? [String: Any]
        let ok = GlanceSpeaker.shared.speak(
          a?["text"] as? String ?? "", rate: a?["rate"] as? Double ?? 0.9)
        result(ok ? nil : FlutterError(code: "tts", message: "Không có giọng en-US", details: nil))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = ch
  }
}
