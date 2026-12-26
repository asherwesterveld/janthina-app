import Flutter
import Foundation
import GoogleCast

final class CastBridge: NSObject,
  GCKDiscoveryManagerListener,
  GCKSessionManagerListener,
  GCKRemoteMediaClientListener,
  GCKGenericChannelDelegate
{
  static let shared = CastBridge()

  private let receiverAppId = "750848E1"
  private let customNamespace = "urn:x-cast:app.janthina.cast"
  private let channelName = "app.janthina.player/cast"

  private var initialized = false
  private var channel: FlutterMethodChannel?
  private var activeSession: GCKCastSession?
  private var attachedClient: GCKRemoteMediaClient?
  private var genericChannel: GCKGenericChannel?
  private var progressTimer: Timer?
  private var pendingResumeMs: Int64?
  private var pendingPlaybackRate: Double?
  private var pendingQueueLoadWorkItem: DispatchWorkItem?
  private var queueLoadGeneration: UInt64 = 0
  private var awaitingInitialStatus = false
  private var lastPlayerState: GCKMediaPlayerState = .unknown

  private override init() {
    super.init()
  }

  func initializeIfNeeded() {
    let setup = { [weak self] in
      guard let self = self, !self.initialized else { return }
      self.initialized = true

      let criteria = GCKDiscoveryCriteria(applicationID: self.receiverAppId)
      let options = GCKCastOptions(discoveryCriteria: criteria)
      options.physicalVolumeButtonsWillControlDeviceVolume = true
      options.disableDiscoveryAutostart = false
      GCKCastContext.setSharedInstanceWith(options)

      let context = GCKCastContext.sharedInstance()
      context.discoveryManager.add(self)
      context.sessionManager.add(self)
      context.discoveryManager.startDiscovery()

      if let existing = context.sessionManager.currentCastSession,
         existing.connectionState == .connected {
        self.attachSession(existing)
      }
    }

    if Thread.isMainThread {
      setup()
    } else {
      DispatchQueue.main.async(execute: setup)
    }
  }

  func attach(messenger: FlutterBinaryMessenger) {
    initializeIfNeeded()
    let methodChannel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleCall(call, result: result)
    }
    channel = methodChannel

    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      if let existing = GCKCastContext.sharedInstance().sessionManager.currentCastSession,
         existing.connectionState == .connected,
         self.activeSession !== existing {
        self.attachSession(existing)
      }
      self.emitDevices()
      self.emitSessionState()
    }
  }

  // MARK: - GCKDiscoveryManagerListener

  func didStartDiscovery(forDeviceCategory deviceCategory: String) {
    emitDevices()
  }

  func willUpdateDeviceList() {}

  func didUpdateDeviceList() {
    emitDevices()
  }

  func didInsert(_ device: GCKDevice, at index: UInt) {
    emitDevices()
  }

  func didUpdate(_ device: GCKDevice, at index: UInt) {
    emitDevices()
  }

  func didRemoveDevice(at index: UInt) {
    emitDevices()
  }

  // MARK: - GCKSessionManagerListener

  func sessionManager(_ sessionManager: GCKSessionManager, didStart session: GCKCastSession) {
    attachSession(session)
  }

  func sessionManager(_ sessionManager: GCKSessionManager, didResumeCastSession session: GCKCastSession) {
    attachSession(session)
  }

  func sessionManager(_ sessionManager: GCKSessionManager, didFailToStart session: GCKCastSession, withError error: Error) {
    detachSession()
    emitSessionState()
  }

  func sessionManager(_ sessionManager: GCKSessionManager, didEnd session: GCKCastSession, withError error: Error?) {
    detachSession()
    emitSessionState()
  }

  func sessionManager(_ sessionManager: GCKSessionManager, didSuspend session: GCKCastSession, with reason: GCKConnectionSuspendReason) {
    NSLog("Janthina Cast: session suspended reason=%ld", reason.rawValue)
  }

  func sessionManager(_ sessionManager: GCKSessionManager, didFailToResume session: GCKCastSession, withError error: Error) {
    detachSession()
    emitSessionState()
  }

  func sessionManager(_ sessionManager: GCKSessionManager, castSession session: GCKCastSession, didReceiveDeviceVolume volume: Float, muted: Bool) {
    emitSessionState()
  }

  // MARK: - GCKRemoteMediaClientListener

  func remoteMediaClient(_ client: GCKRemoteMediaClient, didUpdate mediaStatus: GCKMediaStatus?) {
    let playerState = mediaStatus?.playerState ?? .unknown
    let idleReason = mediaStatus?.idleReason ?? .none

    // Speaker-first adoption: if we just connected, adopt whatever the speaker is playing.
    if awaitingInitialStatus {
      awaitingInitialStatus = false
      if maybeEmitAdoptedMedia(client) {
        emitSessionState()
        lastPlayerState = playerState
        return
      } else {
        invokeDart("onSpeakerIdle", args: nil)
      }
    }

    // Fallback seek if the receiver ignored playPosition and started near 0:00.
    if let pending = pendingResumeMs, playerState == .playing {
      pendingResumeMs = nil
      let curMs = Int64(client.approximateStreamPosition() * 1000.0)
      if curMs < 3000 && pending > 10000 {
        let seekOptions = GCKMediaSeekOptions()
        seekOptions.interval = Double(pending) / 1000.0
        client.seek(with: seekOptions)
      }
    }

    if let pendingRate = pendingPlaybackRate, playerState == .playing {
      pendingPlaybackRate = nil
      let clamped = Float(max(0.5, min(2.0, pendingRate)))
      client.setPlaybackRate(clamped)
    }

    emitSessionState()

    if playerState == .idle &&
       idleReason == .finished &&
       lastPlayerState != .idle {
      invokeDart("onTrackFinished", args: nil)
    }
    lastPlayerState = playerState
  }

  func remoteMediaClientDidUpdateQueue(_ client: GCKRemoteMediaClient) {
    emitSessionState()
  }

  // MARK: - GCKGenericChannelDelegate

  func cast(_ channel: GCKGenericChannel, didReceiveTextMessage message: String, withNamespace protocolNamespace: String) {
    invokeDart(
      "onCustomMessage",
      args: [
        "namespace": protocolNamespace,
        "payload": message,
      ]
    )
  }

  // MARK: - Session Management

  private func attachSession(_ session: GCKCastSession) {
    detachSession()
    activeSession = session

    let customChannel = GCKGenericChannel(namespace: customNamespace)
    customChannel.delegate = self
    session.add(customChannel)
    genericChannel = customChannel

    if let client = session.remoteMediaClient {
      attachedClient = client
      client.add(self)
      awaitingInitialStatus = true
      client.requestStatus()

      DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self, weak client] in
        guard let self = self,
              let client = client,
              self.awaitingInitialStatus,
              self.attachedClient === client else {
          return
        }
        self.awaitingInitialStatus = false
        if !self.maybeEmitAdoptedMedia(client) {
          self.invokeDart("onSpeakerIdle", args: nil)
        }
      }
    }

    startProgressTimer()
    emitSessionState()
    emitDevices()
  }

  private func detachSession() {
    stopProgressTimer()
    queueLoadGeneration &+= 1
    pendingQueueLoadWorkItem?.cancel()
    pendingQueueLoadWorkItem = nil

    if let client = attachedClient {
      client.remove(self)
    }
    attachedClient = nil

    if let session = activeSession, let customChannel = genericChannel {
      session.remove(customChannel)
    }
    genericChannel = nil
    activeSession = nil

    pendingResumeMs = nil
    pendingPlaybackRate = nil
    awaitingInitialStatus = false
    lastPlayerState = .unknown
  }

  private func startProgressTimer() {
    stopProgressTimer()
    let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
      self?.emitSessionState()
    }
    RunLoop.main.add(timer, forMode: .common)
    progressTimer = timer
  }

  private func stopProgressTimer() {
    progressTimer?.invalidate()
    progressTimer = nil
  }

  // MARK: - Serialization

  private func serializeDevices() -> [[String: Any]] {
    let discovery = GCKCastContext.sharedInstance().discoveryManager
    let selectedId = activeSession?.device.deviceID
    var result: [[String: Any]] = []
    let count = discovery.deviceCount
    for i in 0..<count {
      let device = discovery.device(at: i)
      result.append([
        "id": device.deviceID,
        "name": device.friendlyName ?? "Cast Device",
        "model": device.modelName ?? "",
        "isSelected": device.deviceID == selectedId,
      ])
    }
    return result
  }

  private func findDevice(id: String) -> GCKDevice? {
    let discovery = GCKCastContext.sharedInstance().discoveryManager
    let count = discovery.deviceCount
    for i in 0..<count {
      let device = discovery.device(at: i)
      if device.deviceID == id {
        return device
      }
    }
    return nil
  }

  private func safeMs(from seconds: TimeInterval) -> Int64 {
    if seconds.isNaN || !seconds.isFinite || seconds <= 0 {
      return 0
    }
    return Int64((seconds * 1000.0).rounded())
  }

  private func serializeMediaInfo(_ info: GCKMediaInformation) -> [String: Any?] {
    let meta = info.metadata
    let custom = info.customData as? [String: Any]
    let images = meta?.images() as? [GCKImage]
    let artUrl = images?.first?.url.absoluteString
    let title = meta?.string(forKey: kGCKMetadataKeyTitle) ?? "Casting"
    let artist = meta?.string(forKey: kGCKMetadataKeyArtist)
      ?? meta?.string(forKey: kGCKMetadataKeySubtitle)
      ?? ""
    let album = meta?.string(forKey: kGCKMetadataKeyAlbumTitle)
    let durMs = safeMs(from: info.streamDuration)

    let trackId = (custom?["trackId"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    let albumId = (custom?["albumId"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    let artistId = (custom?["artistId"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    let kind = (custom?["kind"] as? String).flatMap { $0.isEmpty ? nil : $0 }

    return [
      "contentId": info.contentURL?.absoluteString ?? info.contentID,
      "title": title,
      "artist": artist,
      "album": album,
      "artworkUrl": artUrl,
      "durationMs": durMs,
      "trackId": trackId,
      "albumId": albumId,
      "artistId": artistId,
      "kind": kind,
    ]
  }

  private func queueItems(from status: GCKMediaStatus) -> [GCKMediaQueueItem] {
    var items: [GCKMediaQueueItem] = []
    let count = status.queueItemCount
    for i in 0..<count {
      if let item = status.queueItem(at: i) {
        items.append(item)
      }
    }
    return items
  }

  private func maybeEmitAdoptedMedia(_ client: GCKRemoteMediaClient) -> Bool {
    guard let status = client.mediaStatus else { return false }
    let pState = status.playerState
    guard pState == .playing || pState == .paused || pState == .buffering else {
      return false
    }
    guard let info = status.mediaInformation else { return false }

    var payload = serializeMediaInfo(info)
    payload["positionMs"] = safeMs(from: client.approximateStreamPosition())
    payload["isPlaying"] = (pState == .playing)

    let items = queueItems(from: status)
    if !items.isEmpty {
      let serializedQueue = items.compactMap { qi in
        serializeMediaInfo(qi.mediaInformation)
      }
      if !serializedQueue.isEmpty {
        payload["queue"] = serializedQueue
      }
    }

    invokeDart("onRemoteMediaAdopted", args: payload)
    return true
  }

  private func buildMediaInfo(from trackMap: [String: Any]) -> GCKMediaInformation? {
    let urlString = (trackMap["url"] as? String) ?? ""
    guard !urlString.isEmpty, let contentURL = URL(string: urlString) else {
      return nil
    }
    let title = (trackMap["title"] as? String) ?? "Track"
    let artist = (trackMap["artist"] as? String) ?? ""
    let album = trackMap["album"] as? String
    let artworkUrl = trackMap["artworkUrl"] as? String
    let trackId = trackMap["trackId"] as? String
    let albumId = trackMap["albumId"] as? String
    let artistId = trackMap["artistId"] as? String
    let kind = trackMap["kind"] as? String
    let durationMs = (trackMap["durationMs"] as? NSNumber)?.int64Value ?? -1

    let meta = GCKMediaMetadata(metadataType: .musicTrack)
    meta.setString(title, forKey: kGCKMetadataKeyTitle)
    meta.setString(artist, forKey: kGCKMetadataKeyArtist)
    if let album = album, !album.isEmpty {
      meta.setString(album, forKey: kGCKMetadataKeyAlbumTitle)
    }
    if let artworkUrl = artworkUrl,
       !artworkUrl.isEmpty,
       let imgUrl = parseHttpArtworkURL(artworkUrl) {
      meta.addImage(GCKImage(url: imgUrl, width: 512, height: 512))
    }

    var custom: [String: Any] = [:]
    if let trackId = trackId, !trackId.isEmpty { custom["trackId"] = trackId }
    if let albumId = albumId, !albumId.isEmpty { custom["albumId"] = albumId }
    if let artistId = artistId, !artistId.isEmpty { custom["artistId"] = artistId }
    if let kind = kind, !kind.isEmpty { custom["kind"] = kind }

    let contentType = resolveAudioContentType(for: contentURL)

    let builder = GCKMediaInformationBuilder(contentURL: contentURL)
    builder.streamType = .buffered
    if let contentType = contentType {
      builder.contentType = contentType
    }
    builder.metadata = meta
    builder.customData = custom
    if durationMs > 0 {
      builder.streamDuration = Double(durationMs) / 1000.0
    }
    return builder.build()
  }

  private func parseHttpArtworkURL(_ raw: String) -> URL? {
    guard let url = URL(string: raw),
          let scheme = url.scheme?.lowercased(),
          (scheme == "http" || scheme == "https"),
          let host = url.host,
          !host.isEmpty else {
      return nil
    }
    return url
  }

  private func resolveAudioContentType(for url: URL) -> String? {
    switch url.pathExtension.lowercased() {
    case "mp3":
      return "audio/mpeg"
    case "m4a", "m4b", "mp4":
      return "audio/mp4"
    case "ogg", "opus":
      return "audio/ogg"
    case "flac":
      return "audio/flac"
    default:
      return nil
    }
  }

  private func buildSessionStateMap() -> [String: Any?] {
    guard let session = activeSession,
          session.connectionState == .connected || session.connectionState == .connecting else {
      return [
        "connected": false,
        "isPlaying": false,
        "isBuffering": false,
        "positionMs": Int64(0),
        "durationMs": Int64(0),
        "volume": 0.6,
      ]
    }
    let device = session.device
    let client = attachedClient ?? session.remoteMediaClient
    let status = client?.mediaStatus
    let pState = status?.playerState ?? .unknown
    let posMs = client.map { safeMs(from: $0.approximateStreamPosition()) } ?? 0
    let durMs = status?.mediaInformation.map { safeMs(from: $0.streamDuration) } ?? 0
    let custom = status?.mediaInformation?.customData as? [String: Any]
    let currentTrackId = (custom?["trackId"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    let vol = Double(max(0.0, min(1.0, session.currentDeviceVolume)))

    return [
      "connected": true,
      "deviceId": device.deviceID,
      "deviceName": device.friendlyName ?? "Cast Device",
      "deviceModel": device.modelName ?? "",
      "volume": vol,
      "isPlaying": pState == .playing,
      "isBuffering": pState == .buffering,
      "positionMs": posMs,
      "durationMs": durMs,
      "currentTrackId": currentTrackId,
    ]
  }

  private func emitDevices() {
    invokeDart("onDevicesChanged", args: serializeDevices())
  }

  private func emitSessionState() {
    invokeDart("onSessionStateChanged", args: buildSessionStateMap())
  }

  private func invokeDart(_ method: String, args: Any?) {
    DispatchQueue.main.async { [weak self] in
      self?.channel?.invokeMethod(method, arguments: args)
    }
  }

  private func trackId(of item: GCKMediaQueueItem) -> String {
    let custom = item.mediaInformation.customData as? [String: Any]
    return (custom?["trackId"] as? String) ?? ""
  }

  // MARK: - MethodChannel Handler

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    initializeIfNeeded()
    let args = call.arguments as? [String: Any] ?? [:]

    DispatchQueue.main.async { [weak self] in
      guard let self = self else {
        result(nil)
        return
      }

      switch call.method {
      case "scanDevices":
        let discovery = GCKCastContext.sharedInstance().discoveryManager
        discovery.passiveScan = false
        discovery.startDiscovery()
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
          discovery.passiveScan = true
        }
        result(self.serializeDevices())

      case "getState":
        result(self.buildSessionStateMap())

      case "syncMediaRouter":
        result(nil)

      case "connect":
        guard let routeId = args["routeId"] as? String,
              let device = self.findDevice(id: routeId) else {
          result(false)
          return
        }
        let started = GCKCastContext.sharedInstance().sessionManager.startSession(with: device)
        result(started)

      case "disconnect":
        GCKCastContext.sharedInstance().sessionManager.endSessionAndStopCasting(true)
        self.detachSession()
        self.emitSessionState()
        result(nil)

      case "loadQueue":
        let rawTracks = args["tracks"] as? [[String: Any]] ?? []
        if rawTracks.isEmpty {
          result(false)
          return
        }
        let rawStart = (args["startIndex"] as? NSNumber)?.intValue ?? 0
        let startIndex = max(0, min(rawTracks.count - 1, rawStart))
        let posMs = max(Int64(0), (args["positionMs"] as? NSNumber)?.int64Value ?? 0)
        let playbackRate = (args["playbackRate"] as? NSNumber)?.doubleValue ?? 1.0

        self.pendingQueueLoadWorkItem?.cancel()
        self.queueLoadGeneration &+= 1
        let generation = self.queueLoadGeneration
        let workItem = DispatchWorkItem { [weak self] in
          guard let self = self,
                self.queueLoadGeneration == generation,
                let session = self.activeSession,
                session.connectionState == .connected,
                let client = self.attachedClient ?? session.remoteMediaClient else {
            return
          }
          self.pendingQueueLoadWorkItem = nil
          self.pendingResumeMs = posMs > 10000 ? posMs : nil
          self.pendingPlaybackRate = abs(playbackRate - 1.0) > 0.01
            ? max(0.5, min(2.0, playbackRate))
            : nil

          let windowStart = max(0, startIndex - 5)
          let windowEnd = min(rawTracks.count, windowStart + 25)
          let slice = rawTracks[windowStart..<windowEnd]
          let localStart = max(0, min(slice.count - 1, startIndex - windowStart))

          var items: [GCKMediaQueueItem] = []
          for trackMap in slice {
            if let info = self.buildMediaInfo(from: trackMap) {
              let itemBuilder = GCKMediaQueueItemBuilder()
              itemBuilder.mediaInformation = info
              itemBuilder.autoplay = true
              itemBuilder.preloadTime = 5.0
              items.append(itemBuilder.build())
            }
          }
          guard !items.isEmpty else { return }

          let safeLocalStart = max(0, min(items.count - 1, localStart))
          let options = GCKMediaQueueLoadOptions()
          options.startIndex = UInt(safeLocalStart)
          options.playPosition = Double(posMs) / 1000.0
          options.repeatMode = .off
          client.queueLoad(items, with: options)
        }
        self.pendingQueueLoadWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.26, execute: workItem)
        result(true)

      case "jumpToTrackId":
        guard let targetId = args["trackId"] as? String,
              !targetId.isEmpty,
              let client = self.attachedClient ?? self.activeSession?.remoteMediaClient,
              let status = client.mediaStatus else {
          result(false)
          return
        }
        let items = self.queueItems(from: status)
        if let match = items.first(where: { self.trackId(of: $0) == targetId }) {
          self.queueLoadGeneration &+= 1
          self.pendingQueueLoadWorkItem?.cancel()
          self.pendingQueueLoadWorkItem = nil
          client.queueJumpToItem(withID: match.itemID)
          result(true)
        } else {
          result(false)
        }

      case "play":
        (self.attachedClient ?? self.activeSession?.remoteMediaClient)?.play()
        result(nil)

      case "pause":
        (self.attachedClient ?? self.activeSession?.remoteMediaClient)?.pause()
        result(nil)

      case "seekTo":
        let posMs = max(Int64(0), (args["positionMs"] as? NSNumber)?.int64Value ?? 0)
        guard let client = self.attachedClient ?? self.activeSession?.remoteMediaClient else {
          result(false)
          return
        }
        let seekOptions = GCKMediaSeekOptions()
        seekOptions.interval = Double(posMs) / 1000.0
        client.seek(with: seekOptions)
        result(true)

      case "setVolume":
        let level = max(0.0, min(1.0, (args["level"] as? NSNumber)?.doubleValue ?? 0.5))
        self.activeSession?.setDeviceVolume(Float(level))
        self.emitSessionState()
        result(nil)

      case "setPlaybackRate":
        let rate = max(0.5, min(2.0, (args["rate"] as? NSNumber)?.doubleValue ?? 1.0))
        (self.attachedClient ?? self.activeSession?.remoteMediaClient)?.setPlaybackRate(Float(rate))
        result(true)

      case "insertTrack":
        guard let trackMap = args["track"] as? [String: Any],
              let client = self.attachedClient ?? self.activeSession?.remoteMediaClient,
              let info = self.buildMediaInfo(from: trackMap) else {
          result(false)
          return
        }
        let beforeTrackId = args["beforeTrackId"] as? String
        let itemBuilder = GCKMediaQueueItemBuilder()
        itemBuilder.mediaInformation = info
        itemBuilder.autoplay = true
        itemBuilder.preloadTime = 5.0
        let item = itemBuilder.build()

        var beforeId: UInt = kGCKMediaQueueInvalidItemID
        if let beforeTrackId = beforeTrackId,
           !beforeTrackId.isEmpty,
           let status = client.mediaStatus {
          let items = self.queueItems(from: status)
          if let match = items.first(where: { self.trackId(of: $0) == beforeTrackId }) {
            beforeId = match.itemID
          }
        }
        client.queueInsert([item], beforeItemWithID: beforeId)
        result(true)

      case "removeTrack":
        guard let targetId = args["trackId"] as? String,
              !targetId.isEmpty,
              let client = self.attachedClient ?? self.activeSession?.remoteMediaClient,
              let status = client.mediaStatus else {
          result(false)
          return
        }
        let items = self.queueItems(from: status)
        if let match = items.first(where: { self.trackId(of: $0) == targetId }) {
          client.queueRemoveItem(withID: match.itemID)
          result(true)
        } else {
          result(false)
        }

      case "moveTrack":
        guard let targetId = args["trackId"] as? String,
              !targetId.isEmpty,
              let client = self.attachedClient ?? self.activeSession?.remoteMediaClient,
              let status = client.mediaStatus else {
          result(false)
          return
        }
        let beforeTrackId = args["beforeTrackId"] as? String
        let expected = args["expectedIds"] as? [String] ?? []
        let items = self.queueItems(from: status)
        let ids = items.map { self.trackId(of: $0) }

        if ids.contains(where: { $0.isEmpty }) ||
           items.contains(where: { $0.itemID == kGCKMediaQueueInvalidItemID }) ||
           expected.filter({ $0 == targetId }).count != 1 ||
           ids.filter({ $0 == targetId }).count != 1 {
          result(false)
          return
        }

        guard let source = ids.firstIndex(of: targetId),
              let expectedIdx = expected.firstIndex(of: targetId) else {
          result(false)
          return
        }
        let start = expectedIdx - source
        let end = start + ids.count
        if start < 0 || end > expected.count || Array(expected[start..<end]) != ids {
          result(false)
          return
        }
        if beforeTrackId == nil && end != expected.count {
          result(false)
          return
        }
        if let beforeTrackId = beforeTrackId {
          if beforeTrackId == targetId ||
             expected.filter({ $0 == beforeTrackId }).count != 1 ||
             !ids.contains(beforeTrackId) {
            result(false)
            return
          }
        }
        let beforeId: UInt
        if let beforeTrackId = beforeTrackId, let beforeIdx = ids.firstIndex(of: beforeTrackId) {
          beforeId = items[beforeIdx].itemID
        } else {
          beforeId = kGCKMediaQueueInvalidItemID
        }
        client.queueMoveItem(withID: items[source].itemID, beforeItemWithID: beforeId)
        result(true)

      case "replaceUpcoming":
        let rawTracks = args["tracks"] as? [[String: Any]] ?? []
        guard let client = self.attachedClient ?? self.activeSession?.remoteMediaClient,
              let status = client.mediaStatus else {
          result(false)
          return
        }
        let currentItemId = status.currentItemID
        let idsToRemove = self.queueItems(from: status)
          .map { NSNumber(value: $0.itemID) }
          .filter { $0.uintValue != currentItemId }

        if !idsToRemove.isEmpty {
          client.queueRemoveItems(withIDs: idsToRemove)
        }
        if !rawTracks.isEmpty {
          var newItems: [GCKMediaQueueItem] = []
          for trackMap in rawTracks.prefix(20) {
            if let info = self.buildMediaInfo(from: trackMap) {
              let itemBuilder = GCKMediaQueueItemBuilder()
              itemBuilder.mediaInformation = info
              itemBuilder.autoplay = true
              itemBuilder.preloadTime = 5.0
              newItems.append(itemBuilder.build())
            }
          }
          if !newItems.isEmpty {
            client.queueInsert(newItems, beforeItemWithID: kGCKMediaQueueInvalidItemID)
          }
        }
        result(true)

      case "setRepeatMode":
        let mode = args["mode"] as? String ?? "off"
        let repeatMode: GCKMediaRepeatMode
        switch mode {
        case "one":
          repeatMode = .single
        case "all":
          repeatMode = .all
        default:
          repeatMode = .off
        }
        (self.attachedClient ?? self.activeSession?.remoteMediaClient)?.queueSetRepeatMode(repeatMode)
        result(nil)

      case "sendCustomMessage":
        let namespace = args["namespace"] as? String ?? ""
        let payload = args["payload"] as? String ?? "{}"
        guard let session = self.activeSession,
              session.connectionState == .connected,
              !namespace.isEmpty else {
          result(false)
          return
        }
        if let customChannel = self.genericChannel, namespace == self.customNamespace {
          var err: GCKError?
          let ok = customChannel.sendTextMessage(payload, error: &err)
          result(ok && err == nil)
        } else {
          let tempChannel = GCKGenericChannel(namespace: namespace)
          session.add(tempChannel)
          var err: GCKError?
          let ok = tempChannel.sendTextMessage(payload, error: &err)
          result(ok && err == nil)
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
