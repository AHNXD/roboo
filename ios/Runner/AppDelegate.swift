import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Lessons must be heard with the Ring/Silent switch on silent.
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    GeneratedPluginRegistrant.register(with: self)
    registerStorageChannel()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Counterpart of saved_lessons_store.dart: saved lessons can be downloaded
  /// again, so they must not fill the student's iCloud backup.
  private func registerStorageChannel() {
    guard let registrar = registrar(forPlugin: "RobooStorage") else { return }
    let channel = FlutterMethodChannel(
      name: "roboo/storage", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "excludeFromBackup", let path = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      var url = URL(fileURLWithPath: path)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      do {
        try url.setResourceValues(values)
        result(nil)
      } catch {
        result(FlutterError(code: "backup_flag", message: nil, details: nil))
      }
    }
  }
}
