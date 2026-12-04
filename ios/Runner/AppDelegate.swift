import Flutter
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

    let shareChannel = FlutterMethodChannel(
      name: "com.itcorner.quran_kareem/share",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    shareChannel.setMethodCallHandler { call, result in
      guard let args = call.arguments as? [String: Any] else {
        result(call.method == "shareText" || call.method == "shareImage" ? false : FlutterMethodNotImplemented)
        return
      }

      let subject = args["subject"] as? String
      let anchorX = args["x"] as? Double
      let anchorY = args["y"] as? Double

      let items: [Any]
      switch call.method {
      case "shareText":
        guard
          let text = (args["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !text.isEmpty
        else {
          result(false)
          return
        }
        items = [text]

      case "shareImage":
        guard
          let typed = args["bytes"] as? FlutterStandardTypedData,
          let image = UIImage(data: typed.data)
        else {
          result(false)
          return
        }
        items = [image]

      default:
        result(FlutterMethodNotImplemented)
        return
      }

      DispatchQueue.main.async {
        let keyWindow = UIApplication.shared.connectedScenes
          .compactMap { $0 as? UIWindowScene }
          .flatMap { $0.windows }
          .first { $0.isKeyWindow }
        guard var presenter = keyWindow?.rootViewController else {
          result(false)
          return
        }
        while let next = presenter.presentedViewController {
          presenter = next
        }

        let activityVC = UIActivityViewController(
          activityItems: items,
          applicationActivities: nil
        )
        if let subject = subject, !subject.isEmpty {
          activityVC.setValue(subject, forKey: "subject")
        }
        if let popover = activityVC.popoverPresentationController {
          popover.sourceView = presenter.view
          let x = anchorX.map { CGFloat($0) } ?? presenter.view.bounds.midX
          let y = anchorY.map { CGFloat($0) } ?? presenter.view.bounds.midY
          popover.sourceRect = CGRect(x: x, y: y, width: 1, height: 1)
          popover.permittedArrowDirections = [.up, .down]
        }
        presenter.present(activityVC, animated: true) {
          result(true)
        }
      }
    }
  }
}
