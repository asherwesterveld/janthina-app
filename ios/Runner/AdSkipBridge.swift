import AVFoundation
import Accelerate
import Flutter
import Foundation
import Network
import Speech
import UIKit
import UserNotifications

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Native iOS bridge for on-device podcast ad analysis & skipping.
///
/// Mirrors the MethodChannel contract (`app.janthina.player/ad_skip`) of
/// `AdSkipBridge.kt` using built-in Apple frameworks only (zero third-party pods):
/// - `AVFoundation` (`AVAssetReader`) for 16 kHz mono PCM RMS/ZCR boundary analysis
///   and 32-bin L2-normalized energy fingerprints
/// - `Speech` (`SFSpeechURLRecognitionRequest`) with on-device recognition when
///   supported by the device locale
/// - `FoundationModels` (`SystemLanguageModel.default` / `LanguageModelSession`)
///   on Apple Intelligence–capable iOS 26+ devices for transcript ad classification
/// - `UIKit` + `Network` for charging & unmetered-network checks
/// - `BackgroundTasks` delegation for overnight charging-only sweeps
final class AdSkipBridge: NSObject {
  static let shared = AdSkipBridge()

  private let channelName = "app.janthina.player/ad_skip"
  private var channel: FlutterMethodChannel?
  private var scheduleProcessingHandler: (() -> Void)?
  private let workQueue = DispatchQueue(
    label: "app.janthina.player.adSkip",
    qos: .utility
  )
  private let pathMonitor = NWPathMonitor()
  private let pathLock = NSLock()
  private var isUnmetered: Bool = true
  private var monitorStarted = false

  private override init() {
    super.init()
  }

  func attach(
    messenger: FlutterBinaryMessenger,
    scheduleProcessing: @escaping () -> Void
  ) {
    scheduleProcessingHandler = scheduleProcessing
    if !monitorStarted {
      monitorStarted = true
      pathMonitor.pathUpdateHandler = { [weak self] path in
        guard let self = self else { return }
        self.pathLock.lock()
        self.isUnmetered = path.status == .satisfied && !path.isExpensive && !path.isConstrained
        self.pathLock.unlock()
      }
      pathMonitor.start(queue: workQueue)
    }

    let ch = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    ch.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    channel = ch
  }

  /// Invoked by `AppDelegate`'s charging-only `BGProcessingTask` so plugged-in
  /// background wakeups analyze downloaded podcast episodes on iOS.
  func triggerChargingSweep(completion: @escaping (Bool) -> Void) {
    DispatchQueue.main.async { [weak self] in
      guard let ch = self?.channel else {
        completion(true)
        return
      }
      ch.invokeMethod("onChargingSweepDue", arguments: nil) { _ in
        completion(true)
      }
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]

    switch call.method {
    case "checkAiCoreStatus":
      result(checkFoundationModelStatus())

    case "downloadAiCoreModel":
      // Apple Intelligence models are managed by iOS Settings, not app-initiated downloads.
      result(checkFoundationModelStatus() == "available")

    case "testGeminiNano":
      testFoundationModel(result: result)

    case "analyzeTranscriptWithGeminiNano":
      let prompt = args["prompt"] as? String ?? ""
      analyzeTranscriptWithFoundationModel(prompt: prompt, result: result)

    case "analyzeAudioFile":
      let filePath = args["filePath"] as? String ?? ""
      workQueue.async { [weak self] in
        let payload = self?.analyzeAudioNative(filePath: filePath)
        DispatchQueue.main.async { result(payload) }
      }

    case "extractFingerprint":
      let filePath = args["filePath"] as? String ?? ""
      let startMs = (args["startMs"] as? NSNumber)?.intValue ?? 0
      let endMs = (args["endMs"] as? NSNumber)?.intValue ?? 0
      workQueue.async { [weak self] in
        let sig = self?.extractFingerprintNative(
          filePath: filePath,
          startMs: startMs,
          endMs: endMs
        ) ?? []
        DispatchQueue.main.async { result(sig) }
      }

    case "checkSpeechStatus":
      result(checkSpeechStatus())

    case "ensureSpeechPermission":
      ensureSpeechPermission(result: result)

    case "transcribeAudioWindow":
      let filePath = args["filePath"] as? String ?? ""
      let startMs = (args["startMs"] as? NSNumber)?.intValue ?? 0
      let durationMs = (args["durationMs"] as? NSNumber)?.intValue ?? 18_000
      workQueue.async { [weak self] in
        let resp = self?.transcribeAudioWindowNative(
          filePath: filePath,
          startMs: startMs,
          durationMs: durationMs
        ) ?? [
          "ok": false,
          "text": "",
          "mode": "apple_speech",
          "bytes": 0,
          "error": "Bridge deallocated",
        ]
        DispatchQueue.main.async { result(resp) }
      }

    case "transcribeAudioFull":
      let filePath = args["filePath"] as? String ?? ""
      let durationMs = (args["durationMs"] as? NSNumber)?.intValue ?? 0
      let chunkMs = (args["chunkMs"] as? NSNumber)?.intValue ?? 30_000
      let maxDurationMs = (args["maxDurationMs"] as? NSNumber)?.intValue ?? (60 * 60 * 1000)
      workQueue.async { [weak self] in
        let resp = self?.transcribeAudioFullNative(
          filePath: filePath,
          durationMs: durationMs,
          chunkMs: chunkMs,
          maxDurationMs: maxDurationMs
        ) ?? [
          "cues": [],
          "firstError": "Bridge deallocated",
          "silentSkipped": 0,
        ]
        DispatchQueue.main.async { result(resp) }
      }

    case "isCharging":
      DispatchQueue.main.async {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let state = UIDevice.current.batteryState
        result(state == .charging || state == .full)
      }

    case "isUnmeteredNetwork":
      pathLock.lock()
      let ok = isUnmetered
      pathLock.unlock()
      result(ok)

    case "scheduleChargingAnalysis",
      "schedulePeriodicChargingSync",
      "schedulePeriodicSmartDownloads":
      scheduleProcessingHandler?()
      result(true)

    case "consumePendingChargingSweep",
      "consumePendingSmartDownload":
      result(false)

    case "consumePendingResults":
      result([])

    case "updateAnalysisNotification",
      "stopAnalysisNotification",
      "notifyChargingSweepComplete",
      "updateSmartDownloadNotification",
      "stopSmartDownloadNotification",
      "notifySmartDownloadComplete":
      result(true)

    case "showAlertNotification":
      let args = call.arguments as? [String: Any]
      let id = args?["id"] as? Int ?? Int(Date().timeIntervalSince1970)
      let title = args?["title"] as? String ?? "Janthina"
      let body = args?["body"] as? String ?? ""
      let center = UNUserNotificationCenter.current()
      center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(
          identifier: "janthina_alert_\(id)",
          content: content,
          trigger: nil
        )
        center.add(req, withCompletionHandler: nil)
      }
      result(true)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Apple Intelligence (FoundationModels, iOS 26+)

  private func checkFoundationModelStatus() -> String {
    #if canImport(FoundationModels)
    if #available(iOS 26.0, *) {
      switch SystemLanguageModel.default.availability {
      case .available:
        return "available"
      case .unavailable(.modelNotReady):
        return "downloadable"
      case .unavailable(.appleIntelligenceNotEnabled):
        return "error:Enable Apple Intelligence in iOS Settings"
      case .unavailable(.deviceNotEligible):
        return "unavailable"
      @unknown default:
        return "unavailable"
      }
    }
    #endif
    return "unavailable"
  }

  private func testFoundationModel(result: @escaping FlutterResult) {
    #if canImport(FoundationModels)
    if #available(iOS 26.0, *) {
      guard SystemLanguageModel.default.isAvailable else {
        result("error:Unavailable:Apple Intelligence not available on this device")
        return
      }
      Task {
        do {
          let session = LanguageModelSession(
            instructions: "Reply concisely."
          )
          let response = try await session.respond(to: "Reply with OK.")
          DispatchQueue.main.async {
            result("ok:\(response.content.trimmingCharacters(in: .whitespacesAndNewlines))")
          }
        } catch {
          DispatchQueue.main.async {
            result("error:\(error.localizedDescription)")
          }
        }
      }
      return
    }
    #endif
    result("error:Unavailable:Requires iOS 26 with Apple Intelligence")
  }

  private func analyzeTranscriptWithFoundationModel(
    prompt: String,
    result: @escaping FlutterResult
  ) {
    guard !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      result("")
      return
    }
    #if canImport(FoundationModels)
    if #available(iOS 26.0, *) {
      guard SystemLanguageModel.default.isAvailable else {
        result("")
        return
      }
      Task {
        do {
          let session = LanguageModelSession(
            instructions:
              "You detect podcast sponsor reads and ads from timestamped transcripts. Return strict JSON array output matching the user's schema with no extra commentary."
          )
          let response = try await session.respond(to: prompt)
          DispatchQueue.main.async {
            result(response.content)
          }
        } catch {
          NSLog("Janthina AdSkip FoundationModels error: \(error)")
          DispatchQueue.main.async {
            result("")
          }
        }
      }
      return
    }
    #endif
    result("")
  }

  // MARK: - Speech Framework (On-Device STT)

  private func preferredSpeechRecognizer() -> SFSpeechRecognizer? {
    if let local = SFSpeechRecognizer(locale: Locale.current), local.isAvailable {
      return local
    }
    return SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
  }

  private func checkSpeechStatus() -> [String: Any] {
    let auth = SFSpeechRecognizer.authorizationStatus()
    guard let recognizer = preferredSpeechRecognizer() else {
      return [
        "available": false,
        "status": "no_recognizer",
        "mode": "none",
      ]
    }
    let onDevice = recognizer.supportsOnDeviceRecognition
    let mode = onDevice ? "apple_speech_on_device" : "apple_speech"
    let status: String
    let available: Bool
    switch auth {
    case .authorized:
      available = recognizer.isAvailable
      status = available ? "ready" : "recognizer_unavailable"
    case .notDetermined:
      available = recognizer.isAvailable
      status = "permission_needed"
    case .denied:
      available = false
      status = "permission_denied"
    case .restricted:
      available = false
      status = "restricted"
    @unknown default:
      available = false
      status = "unknown"
    }
    return [
      "available": available,
      "status": status,
      "mode": mode,
      "onDevice": onDevice,
    ]
  }

  private func ensureSpeechPermission(result: @escaping FlutterResult) {
    let current = SFSpeechRecognizer.authorizationStatus()
    if current == .authorized {
      result(true)
      return
    }
    if current == .denied || current == .restricted {
      result(false)
      return
    }
    SFSpeechRecognizer.requestAuthorization { status in
      DispatchQueue.main.async {
        result(status == .authorized)
      }
    }
  }

  private func transcribeAudioFullNative(
    filePath: String,
    durationMs: Int,
    chunkMs: Int,
    maxDurationMs: Int
  ) -> [String: Any] {
    guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
      return [
        "cues": [],
        "firstError": "Speech recognition permission not granted",
        "silentSkipped": 0,
      ]
    }
    let fileUrl = URL(fileURLWithPath: filePath)
    guard FileManager.default.fileExists(atPath: filePath) else {
      return [
        "cues": [],
        "firstError": "File not found",
        "silentSkipped": 0,
      ]
    }
    let asset = AVURLAsset(url: fileUrl)
    let actualDurationMs = max(
      durationMs,
      Int(CMTimeGetSeconds(asset.duration) * 1000.0)
    )
    let effectiveChunk = max(10_000, chunkMs)
    let limitMs = min(actualDurationMs, maxDurationMs)
    var cues: [[String: Any]] = []
    var firstError: String?
    var silentSkipped = 0

    var start = 0
    while start + 3_000 < limitMs {
      let span = min(effectiveChunk, limitMs - start)
      let resp = transcribeAudioWindowNative(
        filePath: filePath,
        startMs: start,
        durationMs: span
      )
      let text = (resp["text"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      let mode = resp["mode"] as? String ?? ""
      if mode == "silence" {
        silentSkipped += 1
      } else if !text.isEmpty {
        cues.append([
          "startMs": start,
          "text": text,
        ])
      } else if firstError == nil, let err = resp["error"] as? String, !err.isEmpty {
        firstError = err
      }
      start += effectiveChunk
    }

    var out: [String: Any] = [
      "cues": cues,
      "silentSkipped": silentSkipped,
    ]
    if let err = firstError {
      out["firstError"] = err
    }
    return out
  }

  private func transcribeAudioWindowNative(
    filePath: String,
    startMs: Int,
    durationMs: Int
  ) -> [String: Any] {
    guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
      return [
        "ok": false,
        "text": "",
        "mode": "apple_speech",
        "bytes": 0,
        "error": "Speech permission not granted",
      ]
    }
    guard let recognizer = preferredSpeechRecognizer(), recognizer.isAvailable else {
      return [
        "ok": false,
        "text": "",
        "mode": "apple_speech",
        "bytes": 0,
        "error": "Speech recognizer unavailable",
      ]
    }

    let tempUrl = FileManager.default.temporaryDirectory
      .appendingPathComponent("janthina_stt_\(UUID().uuidString).wav")
    defer {
      try? FileManager.default.removeItem(at: tempUrl)
    }

    let writeResult = exportSliceToWav16k(
      filePath: filePath,
      startMs: startMs,
      durationMs: durationMs,
      outputUrl: tempUrl
    )
    if let err = writeResult.error {
      return [
        "ok": false,
        "text": "",
        "mode": "apple_speech",
        "bytes": writeResult.bytes,
        "error": err,
      ]
    }
    if writeResult.rms < 0.008 {
      return [
        "ok": true,
        "text": "",
        "mode": "silence",
        "bytes": writeResult.bytes,
      ]
    }

    let request = SFSpeechURLRecognitionRequest(url: tempUrl)
    request.shouldReportPartialResults = false
    request.taskHint = .dictation
    if recognizer.supportsOnDeviceRecognition {
      request.requiresOnDeviceRecognition = true
    }

    let semaphore = DispatchSemaphore(value: 0)
    let stateLock = NSLock()
    var finished = false
    var transcript = ""
    var errorMsg: String?

    let task = recognizer.recognitionTask(with: request) { recResult, error in
      if let recResult = recResult {
        if recResult.isFinal {
          stateLock.lock()
          if !finished {
            finished = true
            transcript = recResult.bestTranscription.formattedString
            semaphore.signal()
          }
          stateLock.unlock()
        }
      } else if let error = error {
        stateLock.lock()
        if !finished {
          finished = true
          errorMsg = error.localizedDescription
          semaphore.signal()
        }
        stateLock.unlock()
      }
    }

    let waitOutcome = semaphore.wait(timeout: .now() + 25.0)
    if waitOutcome == .timedOut {
      task.cancel()
      return [
        "ok": false,
        "text": "",
        "mode": recognizer.supportsOnDeviceRecognition ? "apple_speech_on_device" : "apple_speech",
        "bytes": writeResult.bytes,
        "error": "Speech recognition timed out",
      ]
    }

    let mode = recognizer.supportsOnDeviceRecognition ? "apple_speech_on_device" : "apple_speech"
    if let err = errorMsg, transcript.isEmpty {
      return [
        "ok": false,
        "text": "",
        "mode": mode,
        "bytes": writeResult.bytes,
        "error": err,
      ]
    }
    return [
      "ok": true,
      "text": transcript.trimmingCharacters(in: .whitespacesAndNewlines),
      "mode": mode,
      "bytes": writeResult.bytes,
    ]
  }

  // MARK: - AVAssetReader Audio Analysis & Fingerprinting

  private func analyzeAudioNative(filePath: String) -> [String: Any]? {
    guard FileManager.default.fileExists(atPath: filePath) else { return nil }
    let asset = AVURLAsset(url: URL(fileURLWithPath: filePath))
    guard let track = asset.tracks(withMediaType: .audio).first else { return nil }

    let totalSeconds = CMTimeGetSeconds(asset.duration)
    guard totalSeconds.isFinite && totalSeconds > 0 else { return nil }
    let durationMs = Int(totalSeconds * 1000.0)
    let buckets = max(1, (durationMs + 4999) / 5000)

    var rmsPer5Sec = Array(repeating: 0.0, count: buckets)
    var zcrPer5Sec = Array(repeating: 0.0, count: buckets)
    var sumSq = Array(repeating: 0.0, count: buckets)
    var zcCount = Array(repeating: 0, count: buckets)
    var sampleCount = Array(repeating: 0, count: buckets)
    var prevSample = Array(repeating: Float(0), count: buckets)
    var hasPrev = Array(repeating: false, count: buckets)

    do {
      let reader = try AVAssetReader(asset: asset)
      let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: 16_000,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 32,
        AVLinearPCMIsFloatKey: true,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ]
      let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
      output.alwaysCopiesSampleData = false
      guard reader.canAdd(output) else { return nil }
      reader.add(output)
      guard reader.startReading() else { return nil }

      var globalSampleIndex: Int64 = 0
      let samplesPerBucket: Int64 = 16_000 * 5

      while reader.status == .reading, let sampleBuffer = output.copyNextSampleBuffer() {
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { continue }
        var length = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        let status = CMBlockBufferGetDataPointer(
          blockBuffer,
          atOffset: 0,
          lengthAtOffsetOut: nil,
          totalLengthOut: &length,
          dataPointerOut: &dataPointer
        )
        guard status == kCMBlockBufferNoErr, let ptr = dataPointer, length >= 4 else { continue }

        let count = length / MemoryLayout<Float>.size
        ptr.withMemoryRebound(to: Float.self, capacity: count) { floats in
          var idx = 0
          while idx < count {
            let bucket = Int(globalSampleIndex / samplesPerBucket)
            if bucket >= buckets { break }
            let remainingInBucket = Int(samplesPerBucket - (globalSampleIndex % samplesPerBucket))
            let chunk = min(count - idx, remainingInBucket)

            var chunkSumSq: Float = 0
            vDSP_svesq(floats.advanced(by: idx), 1, &chunkSumSq, vDSP_Length(chunk))
            sumSq[bucket] += Double(chunkSumSq)

            var zc = 0
            var p = hasPrev[bucket] ? prevSample[bucket] : floats[idx]
            for j in idx..<(idx + chunk) {
              let v = floats[j]
              if (p >= 0 && v < 0) || (p < 0 && v >= 0) {
                zc += 1
              }
              p = v
            }
            prevSample[bucket] = p
            hasPrev[bucket] = true
            zcCount[bucket] += zc
            sampleCount[bucket] += chunk

            globalSampleIndex += Int64(chunk)
            idx += chunk
          }
        }
      }
      reader.cancelReading()
    } catch {
      NSLog("Janthina AdSkip analyzeAudioNative error: \(error)")
      return nil
    }

    for b in 0..<buckets where sampleCount[b] > 0 {
      rmsPer5Sec[b] = sqrt(sumSq[b] / Double(sampleCount[b]))
      zcrPer5Sec[b] = Double(zcCount[b]) / Double(sampleCount[b])
    }

    var silenceBoundaries: [Int] = []
    var musicBoundaries: [Int] = []
    var inSilence = false
    for b in 0..<buckets {
      if rmsPer5Sec[b] < 0.015 {
        if !inSilence {
          silenceBoundaries.append(b * 5000)
          inSilence = true
        }
      } else {
        inSilence = false
      }
      if b > 0 && abs(rmsPer5Sec[b] - rmsPer5Sec[b - 1]) > 0.09 &&
        abs(zcrPer5Sec[b] - zcrPer5Sec[b - 1]) > 0.04
      {
        musicBoundaries.append(b * 5000)
      }
    }

    // Build 32-bin normalized energy windows matching AdSkipBridge.kt exactly.
    var candidateSet: [Int] = []
    var seen = Set<Int>()
    func addCandidate(_ b: Int) {
      let clamped = max(0, min(b, buckets - 1))
      if seen.insert(clamped).inserted {
        candidateSet.append(clamped)
      }
    }
    var tb = 0
    while tb < min(36, buckets) {
      addCandidate(tb)
      tb += 6
    }
    tb = max(0, buckets - 36)
    while tb < buckets {
      addCandidate(tb)
      tb += 6
    }
    for bMs in (silenceBoundaries + musicBoundaries).prefix(40) {
      addCandidate(bMs / 5000)
    }

    var windows: [[String: Any]] = []
    for startB in candidateSet.prefix(60) {
      let endB = min(startB + 6, buckets)
      if endB - startB < 2 { continue }
      let sig = buildSignature(rms: rmsPer5Sec, startIdx: startB, endIdx: endB)
      windows.append([
        "startMs": startB * 5000,
        "endMs": endB * 5000,
        "signature": sig,
      ])
    }

    return [
      "durationMs": durationMs,
      "silenceBoundariesMs": Array(silenceBoundaries.prefix(100)),
      "musicBoundariesMs": Array(musicBoundaries.prefix(100)),
      "rmsPer5Sec": rmsPer5Sec,
      "windows": windows,
    ]
  }

  private func extractFingerprintNative(
    filePath: String,
    startMs: Int,
    endMs: Int
  ) -> [Double] {
    guard endMs > startMs, FileManager.default.fileExists(atPath: filePath) else {
      return []
    }
    let asset = AVURLAsset(url: URL(fileURLWithPath: filePath))
    guard let track = asset.tracks(withMediaType: .audio).first else { return [] }

    var samples: [Double] = []
    do {
      let reader = try AVAssetReader(asset: asset)
      reader.timeRange = CMTimeRange(
        start: CMTime(value: CMTimeValue(startMs), timescale: 1000),
        duration: CMTime(value: CMTimeValue(endMs - startMs), timescale: 1000)
      )
      let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: 16_000,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 32,
        AVLinearPCMIsFloatKey: true,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ]
      let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
      output.alwaysCopiesSampleData = false
      guard reader.canAdd(output) else { return [] }
      reader.add(output)
      guard reader.startReading() else { return [] }

      // Compute 1-second RMS frames across the requested window.
      let frameSize = 16_000
      var frameSumSq = 0.0
      var frameCount = 0
      while reader.status == .reading, let sampleBuffer = output.copyNextSampleBuffer() {
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { continue }
        var length = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        let status = CMBlockBufferGetDataPointer(
          blockBuffer,
          atOffset: 0,
          lengthAtOffsetOut: nil,
          totalLengthOut: &length,
          dataPointerOut: &dataPointer
        )
        guard status == kCMBlockBufferNoErr, let ptr = dataPointer, length >= 4 else { continue }
        let count = length / MemoryLayout<Float>.size
        ptr.withMemoryRebound(to: Float.self, capacity: count) { floats in
          for i in 0..<count {
            let v = Double(floats[i])
            frameSumSq += v * v
            frameCount += 1
            if frameCount >= frameSize {
              samples.append(sqrt(frameSumSq / Double(frameCount)))
              frameSumSq = 0
              frameCount = 0
            }
          }
        }
      }
      if frameCount > 0 {
        samples.append(sqrt(frameSumSq / Double(frameCount)))
      }
      reader.cancelReading()
    } catch {
      return []
    }

    guard !samples.isEmpty else { return [] }
    return buildSignature(rms: samples, startIdx: 0, endIdx: samples.count)
  }

  /// Resamples an energy series into a 32-bin L2-normalized fingerprint vector.
  private func buildSignature(rms: [Double], startIdx: Int, endIdx: Int) -> [Double] {
    let bins = 32
    let len = endIdx - startIdx
    guard len > 0 else { return Array(repeating: 0.0, count: bins) }
    var vec = Array(repeating: 0.0, count: bins)
    for i in 0..<bins {
      let pos = Double(startIdx) + (Double(i) / Double(bins - 1)) * Double(max(0, len - 1))
      let lo = max(startIdx, min(endIdx - 1, Int(floor(pos))))
      let hi = max(startIdx, min(endIdx - 1, Int(ceil(pos))))
      let frac = pos - Double(lo)
      vec[i] = rms[lo] * (1.0 - frac) + rms[hi] * frac
    }
    var normSq = 0.0
    for v in vec { normSq += v * v }
    let norm = sqrt(normSq)
    if norm > 1e-9 {
      for i in 0..<bins { vec[i] /= norm }
    }
    return vec
  }

  /// Exports a slice of an audio file into a 16 kHz mono 16-bit PCM WAV file.
  private func exportSliceToWav16k(
    filePath: String,
    startMs: Int,
    durationMs: Int,
    outputUrl: URL
  ) -> (bytes: Int, rms: Double, error: String?) {
    let asset = AVURLAsset(url: URL(fileURLWithPath: filePath))
    guard let track = asset.tracks(withMediaType: .audio).first else {
      return (0, 0, "No audio track found")
    }
    do {
      let reader = try AVAssetReader(asset: asset)
      reader.timeRange = CMTimeRange(
        start: CMTime(value: CMTimeValue(max(0, startMs)), timescale: 1000),
        duration: CMTime(value: CMTimeValue(max(1000, durationMs)), timescale: 1000)
      )
      let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: 16_000,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
      ]
      let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
      guard reader.canAdd(output) else {
        return (0, 0, "Cannot configure AVAssetReader output")
      }
      reader.add(output)
      guard reader.startReading() else {
        return (0, 0, reader.error?.localizedDescription ?? "Failed to read audio slice")
      }

      var pcm = Data()
      while reader.status == .reading, let sampleBuffer = output.copyNextSampleBuffer() {
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { continue }
        var length = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        let status = CMBlockBufferGetDataPointer(
          blockBuffer,
          atOffset: 0,
          lengthAtOffsetOut: nil,
          totalLengthOut: &length,
          dataPointerOut: &dataPointer
        )
        if status == kCMBlockBufferNoErr, let ptr = dataPointer, length > 0 {
          pcm.append(Data(bytes: ptr, count: length))
        }
      }
      reader.cancelReading()

      var sumSq = 0.0
      let sampleCount = pcm.count / 2
      if sampleCount > 0 {
        pcm.withUnsafeBytes { raw in
          let shorts = raw.bindMemory(to: Int16.self)
          for i in 0..<sampleCount {
            let norm = Double(shorts[i]) / 32768.0
            sumSq += norm * norm
          }
        }
      }
      let rms = sampleCount > 0 ? sqrt(sumSq / Double(sampleCount)) : 0.0

      var wav = Data(capacity: 44 + pcm.count)
      let sampleRate: UInt32 = 16_000
      let channels: UInt16 = 1
      let bitsPerSample: UInt16 = 16
      let byteRate = sampleRate * UInt32(channels) * UInt32(bitsPerSample / 8)
      let blockAlign = channels * (bitsPerSample / 8)
      let dataSize = UInt32(pcm.count)
      let riffSize = 36 + dataSize

      func appendUInt32LE(_ v: UInt32) {
        var le = v.littleEndian
        wav.append(Data(bytes: &le, count: 4))
      }
      func appendUInt16LE(_ v: UInt16) {
        var le = v.littleEndian
        wav.append(Data(bytes: &le, count: 2))
      }

      wav.append("RIFF".data(using: .ascii)!)
      appendUInt32LE(riffSize)
      wav.append("WAVE".data(using: .ascii)!)
      wav.append("fmt ".data(using: .ascii)!)
      appendUInt32LE(16)
      appendUInt16LE(1)
      appendUInt16LE(channels)
      appendUInt32LE(sampleRate)
      appendUInt32LE(byteRate)
      appendUInt16LE(blockAlign)
      appendUInt16LE(bitsPerSample)
      wav.append("data".data(using: .ascii)!)
      appendUInt32LE(dataSize)
      wav.append(pcm)

      try wav.write(to: outputUrl, options: .atomic)
      return (pcm.count, rms, nil)
    } catch {
      return (0, 0, error.localizedDescription)
    }
  }
}
