import AVFoundation
import CoreVideo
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
    shareChannel.setMethodCallHandler { [weak self] call, result in
      guard let args = call.arguments as? [String: Any] else {
        let supported =
          call.method == "shareText" ||
          call.method == "shareImage" ||
          call.method == "shareVideo" ||
          call.method == "composeVideo" ||
          call.method == "shareFile"
        result(supported ? false : FlutterMethodNotImplemented)
        return
      }

      let subject = args["subject"] as? String
      let anchorX = args["x"] as? Double
      let anchorY = args["y"] as? Double

      if call.method == "composeVideo" {
        guard
          let imageTyped = args["imageBytes"] as? FlutterStandardTypedData,
          let audioTyped = args["audioBytes"] as? FlutterStandardTypedData,
          let uiImage = UIImage(data: imageTyped.data),
          let cgImage = uiImage.cgImage
        else {
          result(nil)
          return
        }
        let rawName = (args["fileName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = (rawName?.isEmpty == false ? rawName! : "ayah_share.mp4")
        let bgColor = (args["bgColor"] as? NSNumber)?.uint32Value ?? 0xFF05221B
        let progressRect = (args["progressRect"] as? [NSNumber])?.map { $0.doubleValue }

        self?.composeAyahVideo(
          cgImage: cgImage,
          mp3Data: audioTyped.data,
          fileName: fileName,
          bgColor: bgColor,
          progressRect: progressRect
        ) { videoURL in
          DispatchQueue.main.async {
            guard let videoURL = videoURL else {
              result(nil)
              return
            }
            let attrs = try? FileManager.default.attributesOfItem(atPath: videoURL.path)
            let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
            result(["path": videoURL.path, "sizeBytes": size])
          }
        }
        return
      }

      if call.method == "shareFile" {
        guard
          let path = (args["path"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
          !path.isEmpty,
          FileManager.default.fileExists(atPath: path)
        else {
          result(false)
          return
        }
        self?.presentShareSheet(
          items: [URL(fileURLWithPath: path)],
          subject: subject,
          anchorX: anchorX,
          anchorY: anchorY,
          result: result
        )
        return
      }

      if call.method == "shareVideo" {
        guard
          let imageTyped = args["imageBytes"] as? FlutterStandardTypedData,
          let audioTyped = args["audioBytes"] as? FlutterStandardTypedData,
          let uiImage = UIImage(data: imageTyped.data),
          let cgImage = uiImage.cgImage
        else {
          result(false)
          return
        }
        let rawName = (args["fileName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = (rawName?.isEmpty == false ? rawName! : "ayah_share.mp4")
        let bgColor = (args["bgColor"] as? NSNumber)?.uint32Value ?? 0xFF05221B
        let progressRect = (args["progressRect"] as? [NSNumber])?.map { $0.doubleValue }

        self?.composeAyahVideo(
          cgImage: cgImage,
          mp3Data: audioTyped.data,
          fileName: fileName,
          bgColor: bgColor,
          progressRect: progressRect
        ) { videoURL in
          guard let videoURL = videoURL else {
            DispatchQueue.main.async { result(false) }
            return
          }
          self?.presentShareSheet(
            items: [videoURL],
            subject: subject,
            anchorX: anchorX,
            anchorY: anchorY,
            result: result
          )
        }
        return
      }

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

      self?.presentShareSheet(
        items: items,
        subject: subject,
        anchorX: anchorX,
        anchorY: anchorY,
        result: result
      )
    }
  }

  private func presentShareSheet(
    items: [Any],
    subject: String?,
    anchorX: Double?,
    anchorY: Double?,
    result: @escaping FlutterResult
  ) {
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

  /// دمج صورة بطاقة الآية مع ملف صوت التلاوة في فيديو MP4 (H.264 + AAC) عبر AVFoundation
  private func composeAyahVideo(
    cgImage: CGImage,
    mp3Data: Data,
    fileName: String,
    bgColor: UInt32 = 0xFF05221B,
    progressRect: [Double]? = nil,
    completion: @escaping (URL?) -> Void
  ) {
    DispatchQueue.global(qos: .userInitiated).async {
      let tempDir = FileManager.default.temporaryDirectory
      let stamp = Int(Date().timeIntervalSince1970 * 1000)
      let mp3URL = tempDir.appendingPathComponent("ayah_audio_\(stamp).mp3")
      let silentVideoURL = tempDir.appendingPathComponent("ayah_silent_\(stamp).mp4")
      let finalURL = tempDir.appendingPathComponent(fileName)

      try? FileManager.default.removeItem(at: finalURL)
      try? FileManager.default.removeItem(at: silentVideoURL)

      do {
        try mp3Data.write(to: mp3URL, options: .atomic)
      } catch {
        completion(nil)
        return
      }

      let audioAsset = AVURLAsset(url: mp3URL)
      let duration = audioAsset.duration
      guard duration.isValid, duration.seconds > 0.1 else {
        try? FileManager.default.removeItem(at: mp3URL)
        completion(nil)
        return
      }

      let targetWidth = 1088
      let margin: CGFloat = 20
      let scale = (CGFloat(targetWidth) - margin * 2) / CGFloat(cgImage.width)
      let scaledHeight = CGFloat(cgImage.height) * scale
      let rawHeight = max(1088, Int(scaledHeight + margin * 2))
      let targetHeight = ((rawHeight + 15) / 16) * 16

      let drawW = CGFloat(cgImage.width) * scale
      let drawH = scaledHeight
      let drawRect = CGRect(
        x: (CGFloat(targetWidth) - drawW) / 2.0,
        y: (CGFloat(targetHeight) - drawH) / 2.0,
        width: drawW,
        height: drawH
      )

      var barRectCG: CGRect? = nil
      if let pr = progressRect, pr.count == 4 {
        let bx = drawRect.minX + CGFloat(min(max(pr[0], 0), 1)) * drawRect.width
        let bw = CGFloat(min(max(pr[2], 0), 1)) * drawRect.width
        let bh = CGFloat(min(max(pr[3], 0), 1)) * drawRect.height
        let by = drawRect.maxY - CGFloat(min(max(pr[1] + pr[3], 0), 1)) * drawRect.height
        if bw > 24 && bh > 10 {
          barRectCG = CGRect(x: bx, y: by, width: bw, height: bh)
        }
      }

      let colorSpace = CGColorSpaceCreateDeviceRGB()
      guard let baseCtx = CGContext(
        data: nil,
        width: targetWidth,
        height: targetHeight,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
      ) else {
        try? FileManager.default.removeItem(at: mp3URL)
        completion(nil)
        return
      }
      let r = CGFloat((bgColor >> 16) & 0xFF) / 255.0
      let g = CGFloat((bgColor >> 8) & 0xFF) / 255.0
      let b = CGFloat(bgColor & 0xFF) / 255.0
      baseCtx.setFillColor(red: r, green: g, blue: b, alpha: 1.0)
      baseCtx.fill(CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
      baseCtx.interpolationQuality = .high
      baseCtx.draw(cgImage, in: drawRect)
      guard let baseFrameImage = baseCtx.makeImage() else {
        try? FileManager.default.removeItem(at: mp3URL)
        completion(nil)
        return
      }

      guard let writer = try? AVAssetWriter(outputURL: silentVideoURL, fileType: .mp4) else {
        try? FileManager.default.removeItem(at: mp3URL)
        completion(nil)
        return
      }
      let fps: Double = barRectCG != nil ? 15.0 : 10.0
      let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: targetWidth,
        AVVideoHeightKey: targetHeight,
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: 8_000_000,
          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
          AVVideoMaxKeyFrameIntervalKey: Int(fps * 2),
        ],
      ]
      let writerInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
      let poolAttrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
        kCVPixelBufferWidthKey as String: targetWidth,
        kCVPixelBufferHeightKey as String: targetHeight,
        kCVPixelBufferCGImageCompatibilityKey as String: true,
        kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
      ]
      let adaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: writerInput,
        sourcePixelBufferAttributes: poolAttrs
      )
      guard writer.canAdd(writerInput) else {
        try? FileManager.default.removeItem(at: mp3URL)
        completion(nil)
        return
      }
      writer.add(writerInput)
      writer.startWriting()
      writer.startSession(atSourceTime: .zero)

      let totalSeconds = duration.seconds
      let stepSeconds = 1.0 / fps
      let fullRect = CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight)

      func renderFrame(progress: CGFloat, at cmTime: CMTime) {
        while !writerInput.isReadyForMoreMediaData {
          Thread.sleep(forTimeInterval: 0.005)
        }
        guard let pool = adaptor.pixelBufferPool else { return }
        var pbOut: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pbOut) == kCVReturnSuccess,
              let pb = pbOut else { return }
        CVPixelBufferLockBaseAddress(pb, [])
        if let ctx = CGContext(
          data: CVPixelBufferGetBaseAddress(pb),
          width: targetWidth,
          height: targetHeight,
          bitsPerComponent: 8,
          bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
          space: colorSpace,
          bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) {
          ctx.draw(baseFrameImage, in: fullRect)
          if let barRect = barRectCG {
            self.drawIslamicProgressBar(in: ctx, rect: barRect, progress: progress)
          }
        }
        CVPixelBufferUnlockBaseAddress(pb, [])
        adaptor.append(pb, withPresentationTime: cmTime)
      }

      var t = 0.0
      while t < totalSeconds {
        let progress = CGFloat(min(max(t / totalSeconds, 0.0), 1.0))
        renderFrame(progress: progress, at: CMTime(seconds: t, preferredTimescale: 600))
        t += stepSeconds
      }
      renderFrame(progress: 1.0, at: duration)
      writerInput.markAsFinished()

      let sem = DispatchSemaphore(value: 0)
      writer.finishWriting { sem.signal() }
      sem.wait()

      guard writer.status == .completed else {
        try? FileManager.default.removeItem(at: mp3URL)
        try? FileManager.default.removeItem(at: silentVideoURL)
        completion(nil)
        return
      }

      let composition = AVMutableComposition()
      let videoAsset = AVURLAsset(url: silentVideoURL)
      let timeRange = CMTimeRange(start: .zero, duration: duration)

      if let srcVideo = videoAsset.tracks(withMediaType: .video).first,
         let compVideo = composition.addMutableTrack(
           withMediaType: .video,
           preferredTrackID: kCMPersistentTrackID_Invalid
         ) {
        try? compVideo.insertTimeRange(timeRange, of: srcVideo, at: .zero)
      }
      if let srcAudio = audioAsset.tracks(withMediaType: .audio).first,
         let compAudio = composition.addMutableTrack(
           withMediaType: .audio,
           preferredTrackID: kCMPersistentTrackID_Invalid
         ) {
        try? compAudio.insertTimeRange(timeRange, of: srcAudio, at: .zero)
      }

      guard let exporter = AVAssetExportSession(
        asset: composition,
        presetName: AVAssetExportPresetHighestQuality
      ) else {
        try? FileManager.default.removeItem(at: mp3URL)
        try? FileManager.default.removeItem(at: silentVideoURL)
        completion(nil)
        return
      }
      exporter.outputURL = finalURL
      exporter.outputFileType = .mp4
      exporter.shouldOptimizeForNetworkUse = true
      exporter.exportAsynchronously {
        try? FileManager.default.removeItem(at: mp3URL)
        try? FileManager.default.removeItem(at: silentVideoURL)
        completion(exporter.status == .completed ? finalURL : nil)
      }
    }
  }

  /// رسم شريط التقدّم الإسلامي الذهبي داخل إطار الفيديو على iOS
  private func drawIslamicProgressBar(in ctx: CGContext, rect: CGRect, progress rawProgress: CGFloat) {
    let progress = min(max(rawProgress, 0.0), 1.0)
    let w = rect.width
    let h = rect.height
    guard w > 16, h > 6 else { return }
    let cy = rect.midY

    ctx.saveGState()
    let cs = CGColorSpaceCreateDeviceRGB()

    let capRect = rect.insetBy(dx: 1.0, dy: 1.0)
    let tip = min(h * 0.44, capRect.width * 0.22)
    let capPath = CGMutablePath()
    capPath.move(to: CGPoint(x: capRect.minX, y: cy))
    capPath.addQuadCurve(to: CGPoint(x: capRect.minX + tip, y: capRect.maxY), control: CGPoint(x: capRect.minX + tip * 0.45, y: capRect.maxY))
    capPath.addLine(to: CGPoint(x: capRect.maxX - tip, y: capRect.maxY))
    capPath.addQuadCurve(to: CGPoint(x: capRect.maxX, y: cy), control: CGPoint(x: capRect.maxX - tip * 0.45, y: capRect.maxY))
    capPath.addQuadCurve(to: CGPoint(x: capRect.maxX - tip, y: capRect.minY), control: CGPoint(x: capRect.maxX - tip * 0.45, y: capRect.minY))
    capPath.addLine(to: CGPoint(x: capRect.minX + tip, y: capRect.minY))
    capPath.addQuadCurve(to: CGPoint(x: capRect.minX, y: cy), control: CGPoint(x: capRect.minX + tip * 0.45, y: capRect.minY))
    capPath.closeSubpath()

    ctx.setFillColor(red: 4.0 / 255.0, green: 28.0 / 255.0, blue: 22.0 / 255.0, alpha: 1.0)
    ctx.addPath(capPath)
    ctx.fillPath()
    ctx.setStrokeColor(red: 216.0 / 255.0, green: 181.0 / 255.0, blue: 104.0 / 255.0, alpha: 0.42)
    ctx.setLineWidth(max(1.6, h * 0.036))
    ctx.addPath(capPath)
    ctx.strokePath()

    let padX = max(h * 0.72, 24.0)
    let trackLeft = rect.minX + padX
    let trackRight = max(trackLeft + 8.0, rect.maxX - padX)
    let trackWidth = trackRight - trackLeft
    let trackH = max(6.0, h * 0.17)
    let trackR = trackH / 2.0
    let trackRect = CGRect(x: trackLeft, y: cy - trackR, width: trackWidth, height: trackH)

    func drawDiamond(cx: CGFloat, filled: Bool) {
      let r = h * 0.17
      let dp = CGMutablePath()
      dp.move(to: CGPoint(x: cx, y: cy + r))
      dp.addLine(to: CGPoint(x: cx + r * 1.15, y: cy))
      dp.addLine(to: CGPoint(x: cx, y: cy - r))
      dp.addLine(to: CGPoint(x: cx - r * 1.15, y: cy))
      dp.closeSubpath()
      if filled {
        ctx.setFillColor(red: 216.0 / 255.0, green: 181.0 / 255.0, blue: 104.0 / 255.0, alpha: 0.86)
      } else {
        ctx.setFillColor(red: 11.0 / 255.0, green: 53.0 / 255.0, blue: 42.0 / 255.0, alpha: 1.0)
      }
      ctx.addPath(dp)
      ctx.fillPath()
      ctx.setStrokeColor(red: 216.0 / 255.0, green: 181.0 / 255.0, blue: 104.0 / 255.0, alpha: 0.86)
      ctx.setLineWidth(max(1.4, r * 0.22))
      ctx.addPath(dp)
      ctx.strokePath()
    }

    drawDiamond(cx: trackLeft - h * 0.30, filled: progress > 0.01)
    drawDiamond(cx: trackRight + h * 0.30, filled: progress >= 0.99)

    let trackPath = CGPath(roundedRect: trackRect, cornerWidth: trackR, cornerHeight: trackR, transform: nil)
    ctx.setFillColor(red: 11.0 / 255.0, green: 53.0 / 255.0, blue: 42.0 / 255.0, alpha: 1.0)
    ctx.addPath(trackPath)
    ctx.fillPath()
    ctx.setStrokeColor(red: 216.0 / 255.0, green: 181.0 / 255.0, blue: 104.0 / 255.0, alpha: 0.38)
    ctx.setLineWidth(max(1.2, h * 0.028))
    ctx.addPath(trackPath)
    ctx.strokePath()

    let headX = trackLeft + trackWidth * progress
    let beadR = max(1.6, h * 0.038)
    ctx.setFillColor(red: 216.0 / 255.0, green: 181.0 / 255.0, blue: 104.0 / 255.0, alpha: 0.35)
    for i in 1..<13 {
      let bx = trackLeft + trackWidth * (CGFloat(i) / 13.0)
      if bx > headX + h * 0.24 {
        ctx.fillEllipse(in: CGRect(x: bx - beadR, y: cy - beadR, width: beadR * 2, height: beadR * 2))
      }
    }

    if headX > trackLeft + 2.0 {
      let fillRect = CGRect(x: trackLeft, y: cy - trackR, width: headX - trackLeft, height: trackH)
      let fillPath = CGPath(roundedRect: fillRect, cornerWidth: trackR, cornerHeight: trackR, transform: nil)
      ctx.saveGState()
      ctx.addPath(fillPath)
      ctx.clip()
      let colors = [
        CGColor(colorSpace: cs, components: [143.0 / 255.0, 112.0 / 255.0, 53.0 / 255.0, 1.0])!,
        CGColor(colorSpace: cs, components: [216.0 / 255.0, 181.0 / 255.0, 104.0 / 255.0, 1.0])!,
        CGColor(colorSpace: cs, components: [1.0, 240.0 / 255.0, 194.0 / 255.0, 1.0])!,
      ] as CFArray
      if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 0.65, 1.0]) {
        ctx.drawLinearGradient(
          grad,
          start: CGPoint(x: fillRect.minX, y: cy),
          end: CGPoint(x: fillRect.maxX, y: cy),
          options: []
        )
      }
      ctx.restoreGState()
    }

    let outerR = h * 0.33
    let innerR = h * 0.165
    let starPath = CGMutablePath()
    for i in 0..<16 {
      let angle = CGFloat.pi / 2.0 + CGFloat(i) * (CGFloat.pi / 8.0)
      let r = (i % 2 == 0) ? outerR : innerR
      let pt = CGPoint(x: headX + r * cos(angle), y: cy + r * sin(angle))
      if i == 0 { starPath.move(to: pt) } else { starPath.addLine(to: pt) }
    }
    starPath.closeSubpath()

    ctx.setFillColor(red: 1.0, green: 240.0 / 255.0, blue: 194.0 / 255.0, alpha: 0.25)
    let glowR = outerR * 1.15
    ctx.fillEllipse(in: CGRect(x: headX - glowR, y: cy - glowR, width: glowR * 2, height: glowR * 2))

    ctx.setFillColor(red: 4.0 / 255.0, green: 28.0 / 255.0, blue: 22.0 / 255.0, alpha: 1.0)
    ctx.addPath(starPath)
    ctx.fillPath()
    ctx.setFillColor(red: 216.0 / 255.0, green: 181.0 / 255.0, blue: 104.0 / 255.0, alpha: 0.35)
    ctx.addPath(starPath)
    ctx.fillPath()
    ctx.setStrokeColor(red: 1.0, green: 240.0 / 255.0, blue: 194.0 / 255.0, alpha: 1.0)
    ctx.setLineWidth(max(2.0, h * 0.045))
    ctx.addPath(starPath)
    ctx.strokePath()

    let dotR = h * 0.085
    ctx.setFillColor(red: 1.0, green: 240.0 / 255.0, blue: 194.0 / 255.0, alpha: 1.0)
    ctx.fillEllipse(in: CGRect(x: headX - dotR, y: cy - dotR, width: dotR * 2, height: dotR * 2))

    ctx.restoreGState()
  }
}
