import AVFoundation
import AVKit
import BackgroundTasks
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let airPlayChannelName = "app.janthina.player/airplay"
  private let backgroundChannelName = "app.janthina.player/background_refresh"
  private let podcastRefreshTaskId = "app.janthina.player.podcastRefresh"
  private let smartDownloadTaskId = "app.janthina.player.smartDownload"
  private var backgroundChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    configureAudioSession()
    CastBridge.shared.initializeIfNeeded()
    registerBackgroundTasks()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationDidEnterBackground(_ application: UIApplication) {
    super.applicationDidEnterBackground(application)
    schedulePodcastRefresh()
    scheduleSmartDownloadProcessing()
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "JanthinaAirPlay") {
      let channel = FlutterMethodChannel(
        name: airPlayChannelName,
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { [weak self] call, result in
        if call.method == "showAirPlayPicker" {
          self?.presentAirPlayPicker()
          result(nil)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

      let bgChannel = FlutterMethodChannel(
        name: backgroundChannelName,
        binaryMessenger: registrar.messenger()
      )
      bgChannel.setMethodCallHandler { [weak self] call, result in
        if call.method == "scheduleRefresh" {
          self?.schedulePodcastRefresh()
          self?.scheduleSmartDownloadProcessing()
          result(true)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      backgroundChannel = bgChannel
      CastBridge.shared.attach(messenger: registrar.messenger())
      AdSkipBridge.shared.attach(
        messenger: registrar.messenger(),
        scheduleProcessing: { [weak self] in
          self?.scheduleSmartDownloadProcessing()
        }
      )
    }
  }

  private func configureAudioSession() {
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default, options: [])
    } catch {
      NSLog("Janthina: failed to configure AVAudioSession: \(error)")
    }
  }

  private func registerBackgroundTasks() {
    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: podcastRefreshTaskId,
      using: nil
    ) { [weak self] task in
      guard let refreshTask = task as? BGAppRefreshTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self?.handlePodcastRefresh(refreshTask)
    }

    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: smartDownloadTaskId,
      using: nil
    ) { [weak self] task in
      guard let processingTask = task as? BGProcessingTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self?.handleSmartDownload(processingTask)
    }
  }

  private func schedulePodcastRefresh() {
    let request = BGAppRefreshTaskRequest(identifier: podcastRefreshTaskId)
    request.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
    do {
      try BGTaskScheduler.shared.submit(request)
    } catch {
      NSLog("Janthina: failed to schedule podcast refresh: \(error)")
    }
  }

  private func scheduleSmartDownloadProcessing() {
    let request = BGProcessingTaskRequest(identifier: smartDownloadTaskId)
    request.requiresNetworkConnectivity = true
    request.requiresExternalPower = true
    request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 60 * 60)
    do {
      try BGTaskScheduler.shared.submit(request)
    } catch {
      NSLog("Janthina: failed to schedule smart download task: \(error)")
    }
  }

  private func handlePodcastRefresh(_ task: BGAppRefreshTask) {
    schedulePodcastRefresh()
    let lock = NSLock()
    var completed = false
    let finish: (Bool) -> Void = { success in
      lock.lock()
      defer { lock.unlock() }
      guard !completed else { return }
      completed = true
      task.setTaskCompleted(success: success)
    }
    task.expirationHandler = {
      finish(false)
    }
    DispatchQueue.main.async { [weak self] in
      guard let channel = self?.backgroundChannel else {
        finish(true)
        return
      }
      channel.invokeMethod("onPodcastRefresh", arguments: nil) { _ in
        finish(true)
      }
    }
  }

  private func handleSmartDownload(_ task: BGProcessingTask) {
    scheduleSmartDownloadProcessing()
    let lock = NSLock()
    var completed = false
    let finish: (Bool) -> Void = { success in
      lock.lock()
      defer { lock.unlock() }
      guard !completed else { return }
      completed = true
      task.setTaskCompleted(success: success)
    }
    task.expirationHandler = {
      finish(false)
    }
    DispatchQueue.main.async { [weak self] in
      guard let channel = self?.backgroundChannel else {
        finish(true)
        return
      }
      channel.invokeMethod("onSmartDownload", arguments: nil) { _ in
        AdSkipBridge.shared.triggerChargingSweep { ok in
          finish(ok)
        }
      }
    }
  }

  private func presentAirPlayPicker() {
    DispatchQueue.main.async {
      let routePicker = AVRoutePickerView(frame: .zero)
      routePicker.prioritizesVideoDevices = false
      for subview in routePicker.subviews {
        if let button = subview as? UIButton {
          button.sendActions(for: .touchUpInside)
          break
        }
      }
    }
  }
}
