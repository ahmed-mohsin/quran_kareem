import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.backgroundColor = NSColor(
      red: 14.0 / 255.0,
      green: 90.0 / 255.0,
      blue: 74.0 / 255.0,
      alpha: 1.0
    )

    RegisterGeneratedPlugins(registry: flutterViewController)

    let shareChannel = FlutterMethodChannel(
      name: "com.itcorner.quran_kareem/share",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    shareChannel.setMethodCallHandler { [weak flutterViewController] call, result in
      guard
        let args = call.arguments as? [String: Any],
        let view = flutterViewController?.view
      else {
        result(call.method == "shareText" || call.method == "shareImage" ? false : FlutterMethodNotImplemented)
        return
      }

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
        guard let typed = args["bytes"] as? FlutterStandardTypedData else {
          result(false)
          return
        }
        let rawName = (args["fileName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = (rawName?.isEmpty == false ? rawName! : "ayah_share.png")
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
          try typed.data.write(to: tempURL, options: .atomic)
          items = [tempURL]
        } catch {
          result(false)
          return
        }

      default:
        result(FlutterMethodNotImplemented)
        return
      }

      DispatchQueue.main.async {
        let x = anchorX.map { CGFloat($0) } ?? view.bounds.midX
        let y = anchorY.map { view.bounds.height - CGFloat($0) } ?? view.bounds.midY
        let clampedX = min(max(x, 16), max(16, view.bounds.width - 16))
        let clampedY = min(max(y, 16), max(16, view.bounds.height - 16))
        let rect = NSRect(x: clampedX, y: clampedY, width: 1, height: 1)

        let picker = NSSharingServicePicker(items: items)
        picker.show(relativeTo: rect, of: view, preferredEdge: .minY)
        result(true)
      }
    }

    super.awakeFromNib()
  }
}
