package app.janthina.player

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import android.util.Log
import android.view.KeyEvent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.media.VolumeProviderCompat
import androidx.media.app.NotificationCompat as MediaNotificationCompat
import androidx.mediarouter.media.MediaRouteSelector
import androidx.mediarouter.media.MediaRouter
import com.google.android.gms.cast.Cast
import com.google.android.gms.cast.CastMediaControlIntent
import com.google.android.gms.cast.MediaInfo
import com.google.android.gms.cast.MediaLoadRequestData
import com.google.android.gms.cast.MediaMetadata
import com.google.android.gms.cast.MediaQueueItem
import com.google.android.gms.cast.MediaSeekOptions
import com.google.android.gms.cast.MediaStatus
import com.google.android.gms.cast.framework.CastContext
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.SessionManagerListener
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import com.google.android.gms.common.images.WebImage
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.net.URL
import java.util.concurrent.Executors
import kotlin.math.roundToInt

object CastBridge {
    private const val CHANNEL_NAME = "app.janthina.player/cast"
    private const val CAST_CHANNEL_ID = "app.janthina.player.cast"
    private const val CAST_NOTIFICATION_ID = 4201
    private val mainHandler = Handler(Looper.getMainLooper())
    private val artExecutor = Executors.newSingleThreadExecutor()
    private val channels = mutableMapOf<Int, MethodChannel>()

    private var appContext: Context? = null
    private var castContext: CastContext? = null
    private var mediaRouter: MediaRouter? = null
    private var routeSelector: MediaRouteSelector? = null
    private var activeSession: CastSession? = null
    private var attachedClient: RemoteMediaClient? = null
    private var initialized = false
    private var pendingResumeMs: Long? = null
    private var pendingQueueLoadRunnable: Runnable? = null
    private var awaitingInitialStatus = false
    private var lastPlayerState: Int = MediaStatus.PLAYER_STATE_UNKNOWN
    private var castVolumeSession: MediaSessionCompat? = null
    private var castVolumeProvider: VolumeProviderCompat? = null
    private var cachedArtUrl: String? = null
    private var cachedArtBitmap: Bitmap? = null
    private var loadingArtUrl: String? = null
    private var lastNotifKey: String? = null
    private var castChannelCreated = false

    private val routeCallback = object : MediaRouter.Callback() {
        override fun onRouteAdded(router: MediaRouter, route: MediaRouter.RouteInfo) = emitDevices()
        override fun onRouteRemoved(router: MediaRouter, route: MediaRouter.RouteInfo) = emitDevices()
        override fun onRouteChanged(router: MediaRouter, route: MediaRouter.RouteInfo) = emitDevices()
        override fun onRouteSelected(router: MediaRouter, route: MediaRouter.RouteInfo, reason: Int) = emitDevices()
        override fun onRouteUnselected(router: MediaRouter, route: MediaRouter.RouteInfo, reason: Int) = emitDevices()
    }

    private val castVolumeListener = object : Cast.Listener() {
        override fun onVolumeChanged() {
            val s = activeSession
            if (s != null) {
                castVolumeProvider?.currentVolume =
                    (s.volume * 20.0).roundToInt().coerceIn(0, 20)
            }
            emitSessionState()
        }
    }

    private val progressListener = RemoteMediaClient.ProgressListener { progressMs, durationMs ->
        emitSessionState(overridePosMs = progressMs, overrideDurMs = durationMs)
    }

    private val remoteMediaCallback = object : RemoteMediaClient.Callback() {
        override fun onStatusUpdated() {
            val client = attachedClient ?: return
            val status = client.mediaStatus
            val playerState = status?.playerState ?: MediaStatus.PLAYER_STATE_UNKNOWN
            val idleReason = status?.idleReason ?: MediaStatus.IDLE_REASON_NONE

            // Speaker-first adoption: if we just connected, adopt whatever the speaker is playing!
            if (awaitingInitialStatus) {
                awaitingInitialStatus = false
                if (maybeEmitAdoptedMedia(client)) {
                    emitSessionState()
                    lastPlayerState = playerState
                    return
                } else {
                    invokeDart("onSpeakerIdle", null)
                }
            }

            // Only issue fallback seek if receiver genuinely ignored currentTime and started near 0:00
            val pending = pendingResumeMs
            if (pending != null && playerState == MediaStatus.PLAYER_STATE_PLAYING) {
                pendingResumeMs = null
                val cur = client.approximateStreamPosition
                if (cur < 3000L && pending > 10000L) {
                    client.seek(MediaSeekOptions.Builder().setPosition(pending).build())
                }
            }

            emitSessionState()

            if (playerState == MediaStatus.PLAYER_STATE_IDLE &&
                idleReason == MediaStatus.IDLE_REASON_FINISHED &&
                lastPlayerState != MediaStatus.PLAYER_STATE_IDLE
            ) {
                invokeDart("onTrackFinished", null)
            }
            lastPlayerState = playerState
        }

        override fun onMetadataUpdated() {
            emitSessionState()
        }

        override fun onQueueStatusUpdated() {
            emitSessionState()
        }
    }

    private val sessionListener = object : SessionManagerListener<CastSession> {
        override fun onSessionStarting(session: CastSession) {}

        override fun onSessionStarted(session: CastSession, sessionId: String) {
            attachSession(session)
        }

        override fun onSessionStartFailed(session: CastSession, error: Int) {
            detachSession()
            emitSessionState()
        }

        override fun onSessionEnding(session: CastSession) {}

        override fun onSessionEnded(session: CastSession, error: Int) {
            detachSession()
            emitSessionState()
        }

        override fun onSessionResuming(session: CastSession, sessionId: String) {}

        override fun onSessionResumed(session: CastSession, wasSuspended: Boolean) {
            attachSession(session)
        }

        override fun onSessionResumeFailed(session: CastSession, error: Int) {
            detachSession()
            emitSessionState()
        }

        override fun onSessionSuspended(session: CastSession, reason: Int) {
            emitSessionState()
        }
    }

    fun handleVolumeKey(event: KeyEvent): Boolean {
        val session = activeSession ?: return false
        if (!session.isConnected) return false
        val code = event.keyCode
        if (code != KeyEvent.KEYCODE_VOLUME_UP && code != KeyEvent.KEYCODE_VOLUME_DOWN) {
            return false
        }
        if (event.action == KeyEvent.ACTION_DOWN) {
            try {
                val direction = if (code == KeyEvent.KEYCODE_VOLUME_UP) {
                    AudioManager.ADJUST_RAISE
                } else {
                    AudioManager.ADJUST_LOWER
                }
                val volSession = castVolumeSession
                if (volSession != null) {
                    volSession.controller.adjustVolume(direction, AudioManager.FLAG_SHOW_UI)
                } else {
                    val delta = if (code == KeyEvent.KEYCODE_VOLUME_UP) 0.05 else -0.05
                    session.volume = (session.volume + delta).coerceIn(0.0, 1.0)
                    emitSessionState()
                }
            } catch (_: Throwable) {
            }
        }
        return true
    }

    fun attach(context: Context, engine: FlutterEngine) {
        appContext = context.applicationContext
        val key = System.identityHashCode(engine)
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler { call, result -> handleCall(call, result) }
        channels[key] = channel
        ensureInitialized()
    }

    private fun ensureInitialized() {
        if (initialized) return
        val ctx = appContext ?: return
        initialized = true
        mainHandler.post {
            try {
                val selector = MediaRouteSelector.Builder()
                    .addControlCategory(
                        CastMediaControlIntent.categoryForCast(
                            ctx.getString(R.string.cast_receiver_app_id)
                        )
                    )
                    .build()
                routeSelector = selector
                val router = MediaRouter.getInstance(ctx)
                mediaRouter = router
                router.addCallback(
                    selector,
                    routeCallback,
                    MediaRouter.CALLBACK_FLAG_REQUEST_DISCOVERY
                )

                CastContext.getSharedInstance(ctx, Executors.newSingleThreadExecutor())
                    .addOnSuccessListener { cc ->
                        mainHandler.post {
                            castContext = cc
                            cc.sessionManager.addSessionManagerListener(
                                sessionListener,
                                CastSession::class.java
                            )
                            val existing = cc.sessionManager.currentCastSession
                            if (existing != null && existing.isConnected) {
                                attachSession(existing)
                            }
                            emitDevices()
                        }
                    }
            } catch (_: Throwable) {
            }
        }
    }

    private fun attachSession(session: CastSession) {
        detachSession()
        activeSession = session
        appContext?.let {
            com.ryanheise.audioservice.AudioServiceRebinder.dismissLocalNotification(it)
        }
        try {
            session.addCastListener(castVolumeListener)
        } catch (_: Throwable) {
        }
        val ctx = appContext
        if (ctx != null) {
            try {
                val initialStep = (session.volume * 20.0).roundToInt().coerceIn(0, 20)
                val provider = object : VolumeProviderCompat(
                    VOLUME_CONTROL_ABSOLUTE,
                    20,
                    initialStep
                ) {
                    override fun onSetVolumeTo(volume: Int) {
                        val clamped = volume.coerceIn(0, 20)
                        try {
                            activeSession?.volume = clamped / 20.0
                            currentVolume = clamped
                            emitSessionState()
                        } catch (_: Throwable) {
                        }
                    }

                    override fun onAdjustVolume(direction: Int) {
                        val delta = when (direction) {
                            AudioManager.ADJUST_RAISE -> 1
                            AudioManager.ADJUST_LOWER -> -1
                            else -> 0
                        }
                        if (delta == 0) return
                        val nextStep = (currentVolume + delta).coerceIn(0, 20)
                        try {
                            activeSession?.volume = nextStep / 20.0
                            currentVolume = nextStep
                            emitSessionState()
                        } catch (_: Throwable) {
                        }
                    }
                }
                val launchIntent = Intent(ctx, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val launchPendingIntent = PendingIntent.getActivity(
                    ctx,
                    0,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                val ms = MediaSessionCompat(ctx, "JanthinaCastVolume").apply {
                    setFlags(
                        MediaSessionCompat.FLAG_HANDLES_MEDIA_BUTTONS or
                            MediaSessionCompat.FLAG_HANDLES_TRANSPORT_CONTROLS
                    )
                    setSessionActivity(launchPendingIntent)
                    setCallback(object : MediaSessionCompat.Callback() {
                        override fun onPlay() {
                            (attachedClient ?: activeSession?.remoteMediaClient)?.play()
                        }

                        override fun onPause() {
                            (attachedClient ?: activeSession?.remoteMediaClient)?.pause()
                        }

                        override fun onSkipToNext() {
                            val client = attachedClient ?: activeSession?.remoteMediaClient ?: return
                            val hasQueue = (client.mediaStatus?.queueItems?.size ?: 0) > 1
                            if (hasQueue) {
                                client.queueNext(null)
                            } else {
                                invokeDart("onTrackFinished", null)
                            }
                        }

                        override fun onSkipToPrevious() {
                            val client = attachedClient ?: activeSession?.remoteMediaClient ?: return
                            val hasQueue = (client.mediaStatus?.queueItems?.size ?: 0) > 1
                            if (hasQueue) {
                                client.queuePrev(null)
                            }
                        }

                        override fun onSeekTo(pos: Long) {
                            (attachedClient ?: activeSession?.remoteMediaClient)?.seek(
                                MediaSeekOptions.Builder().setPosition(pos.coerceAtLeast(0L)).build()
                            )
                        }

                        override fun onStop() {
                            try {
                                castContext?.sessionManager?.endCurrentSession(true)
                            } catch (_: Throwable) {
                            }
                        }
                    }, mainHandler)
                    setPlaybackToRemote(provider)
                    setPlaybackState(
                        PlaybackStateCompat.Builder()
                            .setActions(
                                PlaybackStateCompat.ACTION_PLAY or
                                    PlaybackStateCompat.ACTION_PAUSE or
                                    PlaybackStateCompat.ACTION_PLAY_PAUSE or
                                    PlaybackStateCompat.ACTION_SKIP_TO_NEXT or
                                    PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS or
                                    PlaybackStateCompat.ACTION_SEEK_TO or
                                    PlaybackStateCompat.ACTION_STOP
                            )
                            .setState(PlaybackStateCompat.STATE_PAUSED, 0L, 0f)
                            .build()
                    )
                    isActive = true
                }
                castVolumeProvider = provider
                castVolumeSession = ms
                mediaRouter?.setMediaSessionCompat(ms)
            } catch (_: Throwable) {
            }
        }
        val client = session.remoteMediaClient
        attachedClient = client
        if (client != null) {
            client.registerCallback(remoteMediaCallback)
            client.addProgressListener(progressListener, 250L)
            awaitingInitialStatus = true
            // Request fresh status immediately so we adopt any running media on the speaker
            client.requestStatus()
            // Fallback timeout in case speaker is idle and doesn't emit a status update
            mainHandler.postDelayed({
                if (awaitingInitialStatus && attachedClient == client) {
                    awaitingInitialStatus = false
                    if (!maybeEmitAdoptedMedia(client)) {
                        invokeDart("onSpeakerIdle", null)
                    }
                }
            }, 1400L)
        }
        emitSessionState()
        emitDevices()
    }

    private fun detachSession() {
        attachedClient?.let { client ->
            try {
                client.unregisterCallback(remoteMediaCallback)
                client.removeProgressListener(progressListener)
            } catch (_: Throwable) {
            }
        }
        attachedClient = null
        activeSession?.let { s ->
            try {
                s.removeCastListener(castVolumeListener)
            } catch (_: Throwable) {
            }
        }
        activeSession = null
        pendingResumeMs = null
        pendingQueueLoadRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingQueueLoadRunnable = null
        awaitingInitialStatus = false
        lastPlayerState = MediaStatus.PLAYER_STATE_UNKNOWN
        try {
            mediaRouter?.setMediaSessionCompat(null)
        } catch (_: Throwable) {
        }
        try {
            castVolumeSession?.isActive = false
            castVolumeSession?.release()
        } catch (_: Throwable) {
        }
        castVolumeSession = null
        castVolumeProvider = null
        cachedArtUrl = null
        cachedArtBitmap = null
        loadingArtUrl = null
        lastNotifKey = null
        appContext?.let { ctx ->
            try {
                NotificationManagerCompat.from(ctx).cancel(CAST_NOTIFICATION_ID)
            } catch (_: Throwable) {
            }
        }
        com.ryanheise.audioservice.AudioServiceRebinder.rebindListener()
    }

    private fun serializeMediaInfo(info: MediaInfo): HashMap<String, Any?> {
        val meta = info.metadata
        val custom = info.customData
        val artUrl = meta?.images?.firstOrNull()?.url?.toString()
        return hashMapOf(
            "contentId" to info.contentId,
            "title" to (meta?.getString(MediaMetadata.KEY_TITLE) ?: "Casting"),
            "artist" to (meta?.getString(MediaMetadata.KEY_ARTIST)
                ?: meta?.getString(MediaMetadata.KEY_SUBTITLE) ?: ""),
            "album" to meta?.getString(MediaMetadata.KEY_ALBUM_TITLE),
            "artworkUrl" to artUrl,
            "durationMs" to info.streamDuration,
            "trackId" to custom?.optString("trackId", "")?.takeIf { it.isNotEmpty() },
            "albumId" to custom?.optString("albumId", "")?.takeIf { it.isNotEmpty() },
            "artistId" to custom?.optString("artistId", "")?.takeIf { it.isNotEmpty() },
            "kind" to custom?.optString("kind", "")?.takeIf { it.isNotEmpty() }
        )
    }

    private fun maybeEmitAdoptedMedia(client: RemoteMediaClient): Boolean {
        val status = client.mediaStatus ?: return false
        val pState = status.playerState
        if (pState != MediaStatus.PLAYER_STATE_PLAYING &&
            pState != MediaStatus.PLAYER_STATE_PAUSED &&
            pState != MediaStatus.PLAYER_STATE_BUFFERING
        ) {
            return false
        }
        val info = status.mediaInfo ?: return false
        val payload = serializeMediaInfo(info)
        payload["positionMs"] = client.approximateStreamPosition.coerceAtLeast(0L)
        payload["isPlaying"] = (pState == MediaStatus.PLAYER_STATE_PLAYING)

        // Include full Cast queue items if present so Up Next is restored too!
        val qItems = status.queueItems
        if (!qItems.isNullOrEmpty()) {
            val serializedQueue = qItems.mapNotNull { qi ->
                qi.media?.let { serializeMediaInfo(it) }
            }
            if (serializedQueue.isNotEmpty()) {
                payload["queue"] = serializedQueue
            }
        }
        invokeDart("onRemoteMediaAdopted", payload)
        return true
    }

    private fun buildMediaInfo(trackMap: Map<*, *>): MediaInfo {
        val url = (trackMap["url"] as? String) ?: ""
        val title = (trackMap["title"] as? String) ?: "Track"
        val artist = (trackMap["artist"] as? String) ?: ""
        val album = trackMap["album"] as? String
        val artworkUrl = trackMap["artworkUrl"] as? String
        val trackId = trackMap["trackId"] as? String
        val albumId = trackMap["albumId"] as? String
        val artistId = trackMap["artistId"] as? String
        val kind = trackMap["kind"] as? String
        val durationMs = (trackMap["durationMs"] as? Number)?.toLong() ?: -1L

        val meta = MediaMetadata(MediaMetadata.MEDIA_TYPE_MUSIC_TRACK).apply {
            putString(MediaMetadata.KEY_TITLE, title)
            putString(MediaMetadata.KEY_ARTIST, artist)
            if (!album.isNullOrEmpty()) {
                putString(MediaMetadata.KEY_ALBUM_TITLE, album)
            }
            if (!artworkUrl.isNullOrEmpty()) {
                addImage(WebImage(Uri.parse(artworkUrl)))
            }
        }
        val custom = JSONObject().apply {
            if (!trackId.isNullOrEmpty()) put("trackId", trackId)
            if (!albumId.isNullOrEmpty()) put("albumId", albumId)
            if (!artistId.isNullOrEmpty()) put("artistId", artistId)
            if (!kind.isNullOrEmpty()) put("kind", kind)
        }
        val lowerUrl = url.lowercase()
        val contentType: String? = when {
            lowerUrl.contains(".mp3") -> "audio/mpeg"
            lowerUrl.contains(".m4a") || lowerUrl.contains(".m4b") || lowerUrl.contains(".mp4") -> "audio/mp4"
            lowerUrl.contains(".ogg") || lowerUrl.contains(".opus") -> "audio/ogg"
            lowerUrl.contains(".flac") -> "audio/flac"
            else -> null
        }
        val builder = MediaInfo.Builder(url)
            .setStreamType(MediaInfo.STREAM_TYPE_BUFFERED)
            .setMetadata(meta)
            .setCustomData(custom)
        if (contentType != null) {
            builder.setContentType(contentType)
        }
        if (durationMs > 0L) {
            builder.setStreamDuration(durationMs)
        }
        return builder.build()
    }

    private fun serializeRoutes(): List<Map<String, Any?>> {
        val router = mediaRouter ?: return emptyList()
        val selector = routeSelector ?: return emptyList()
        return router.routes
            .filter { !it.isDefault && it.isEnabled && it.matchesSelector(selector) }
            .map { route ->
                hashMapOf<String, Any?>(
                    "id" to route.id,
                    "name" to route.name,
                    "model" to (route.description ?: ""),
                    "isSelected" to route.isSelected
                )
            }
    }

    private fun buildSessionStateMap(
        overridePosMs: Long? = null,
        overrideDurMs: Long? = null
    ): Map<String, Any?> {
        val session = activeSession
        val connected = session != null && session.isConnected
        if (!connected) {
            return hashMapOf(
                "connected" to false,
                "isPlaying" to false,
                "isBuffering" to false,
                "positionMs" to 0L,
                "durationMs" to 0L,
                "volume" to 0.6
            )
        }
        val device = session!!.castDevice
        val client = attachedClient ?: session.remoteMediaClient
        val status = client?.mediaStatus
        val pState = status?.playerState ?: MediaStatus.PLAYER_STATE_UNKNOWN
        val posMs = overridePosMs ?: (client?.approximateStreamPosition ?: 0L)
        val durMs = overrideDurMs ?: (status?.mediaInfo?.streamDuration ?: 0L)
        val currentTrackId = status?.mediaInfo?.customData?.optString("trackId", "")?.takeIf { it.isNotEmpty() }
        val vol = try {
            session.volume.coerceIn(0.0, 1.0)
        } catch (_: Throwable) {
            0.6
        }
        return hashMapOf(
            "connected" to true,
            "deviceId" to (device?.deviceId ?: ""),
            "deviceName" to (device?.friendlyName ?: "Cast Device"),
            "deviceModel" to (device?.modelName ?: ""),
            "volume" to vol,
            "isPlaying" to (pState == MediaStatus.PLAYER_STATE_PLAYING),
            "isBuffering" to (pState == MediaStatus.PLAYER_STATE_BUFFERING),
            "positionMs" to posMs.coerceAtLeast(0L),
            "durationMs" to durMs.coerceAtLeast(0L),
            "currentTrackId" to currentTrackId
        )
    }

    private fun ensureCastNotificationChannel(ctx: Context) {
        if (castChannelCreated) return
        castChannelCreated = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            if (nm != null && nm.getNotificationChannel(CAST_CHANNEL_ID) == null) {
                val ch = NotificationChannel(
                    CAST_CHANNEL_ID,
                    "Cast Playback",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    setShowBadge(false)
                }
                nm.createNotificationChannel(ch)
            }
        }
    }

    private fun updateCastMediaSessionAndNotification(
        overridePosMs: Long? = null,
        overrideDurMs: Long? = null
    ) {
        val session = activeSession
        val ms = castVolumeSession
        val ctx = appContext
        if (session == null || !session.isConnected || ms == null || ctx == null) return

        val client = attachedClient ?: session.remoteMediaClient
        val status = client?.mediaStatus
        val info = status?.mediaInfo
        val meta = info?.metadata
        val title = meta?.getString(MediaMetadata.KEY_TITLE)
            ?: session.castDevice?.friendlyName
            ?: "Casting"
        val artist = meta?.getString(MediaMetadata.KEY_ARTIST)
            ?: meta?.getString(MediaMetadata.KEY_SUBTITLE)
            ?: ""
        val album = meta?.getString(MediaMetadata.KEY_ALBUM_TITLE) ?: ""
        val artUrl = meta?.images?.firstOrNull()?.url?.toString()
        val deviceName = session.castDevice?.friendlyName ?: "Cast Device"

        val pState = status?.playerState ?: MediaStatus.PLAYER_STATE_UNKNOWN
        val isPlaying = pState == MediaStatus.PLAYER_STATE_PLAYING
        val compatState = when (pState) {
            MediaStatus.PLAYER_STATE_PLAYING -> PlaybackStateCompat.STATE_PLAYING
            MediaStatus.PLAYER_STATE_PAUSED -> PlaybackStateCompat.STATE_PAUSED
            MediaStatus.PLAYER_STATE_BUFFERING -> PlaybackStateCompat.STATE_BUFFERING
            else -> PlaybackStateCompat.STATE_NONE
        }
        val posMs = (overridePosMs ?: client?.approximateStreamPosition ?: 0L).coerceAtLeast(0L)
        val durMs = (overrideDurMs ?: info?.streamDuration ?: 0L).coerceAtLeast(0L)

        if (!artUrl.isNullOrEmpty() && artUrl != cachedArtUrl && artUrl != loadingArtUrl) {
            loadingArtUrl = artUrl
            artExecutor.execute {
                val bmp = try {
                    URL(artUrl).openStream().use { BitmapFactory.decodeStream(it) }
                } catch (_: Throwable) {
                    null
                }
                mainHandler.post {
                    if (loadingArtUrl == artUrl) {
                        loadingArtUrl = null
                        cachedArtUrl = artUrl
                        cachedArtBitmap = bmp
                        updateCastMediaSessionAndNotification()
                    }
                }
            }
        } else if (artUrl.isNullOrEmpty()) {
            cachedArtUrl = null
            cachedArtBitmap = null
        }

        val activeArt = if (artUrl == cachedArtUrl) cachedArtBitmap else null

        val metaBuilder = MediaMetadataCompat.Builder()
            .putString(MediaMetadataCompat.METADATA_KEY_TITLE, title)
            .putString(MediaMetadataCompat.METADATA_KEY_ARTIST, artist)
        if (album.isNotEmpty()) {
            metaBuilder.putString(MediaMetadataCompat.METADATA_KEY_ALBUM, album)
        }
        if (durMs > 0L) {
            metaBuilder.putLong(MediaMetadataCompat.METADATA_KEY_DURATION, durMs)
        }
        if (activeArt != null) {
            metaBuilder.putBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART, activeArt)
        }
        ms.setMetadata(metaBuilder.build())

        ms.setPlaybackState(
            PlaybackStateCompat.Builder()
                .setActions(
                    PlaybackStateCompat.ACTION_PLAY or
                        PlaybackStateCompat.ACTION_PAUSE or
                        PlaybackStateCompat.ACTION_PLAY_PAUSE or
                        PlaybackStateCompat.ACTION_SKIP_TO_NEXT or
                        PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS or
                        PlaybackStateCompat.ACTION_SEEK_TO or
                        PlaybackStateCompat.ACTION_STOP
                )
                .setState(compatState, posMs, if (isPlaying) 1f else 0f)
                .build()
        )

        val notifKey = "$title|$artist|$deviceName|$isPlaying|${activeArt != null}|${artUrl.orEmpty()}"
        if (notifKey != lastNotifKey) {
            lastNotifKey = notifKey
            ensureCastNotificationChannel(ctx)
            val launchIntent = Intent(ctx, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val launchPendingIntent = PendingIntent.getActivity(
                ctx,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val builder = NotificationCompat.Builder(ctx, CAST_CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher_monochrome)
                .setContentTitle(title)
                .setContentText(artist)
                .setSubText(deviceName)
                .setContentIntent(launchPendingIntent)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setOngoing(isPlaying)
                .setOnlyAlertOnce(true)
                .setStyle(
                    MediaNotificationCompat.MediaStyle()
                        .setMediaSession(ms.sessionToken)
                )
            if (activeArt != null) {
                builder.setLargeIcon(activeArt)
            }
            try {
                NotificationManagerCompat.from(ctx).notify(CAST_NOTIFICATION_ID, builder.build())
            } catch (_: Throwable) {
            }
        }
    }

    private fun emitDevices() = invokeDart("onDevicesChanged", serializeRoutes())

    private fun emitSessionState(
        overridePosMs: Long? = null,
        overrideDurMs: Long? = null
    ) {
        updateCastMediaSessionAndNotification(overridePosMs, overrideDurMs)
        invokeDart("onSessionStateChanged", buildSessionStateMap(overridePosMs, overrideDurMs))
    }

    private fun invokeDart(method: String, args: Any?) {
        mainHandler.post {
            val iter = channels.entries.iterator()
            while (iter.hasNext()) {
                val entry = iter.next()
                try {
                    entry.value.invokeMethod(method, args)
                } catch (_: Throwable) {
                    iter.remove()
                }
            }
        }
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        ensureInitialized()
        when (call.method) {
            "scanDevices" -> {
                mainHandler.post {
                    val router = mediaRouter
                    val selector = routeSelector
                    if (router != null && selector != null) {
                        router.removeCallback(routeCallback)
                        router.addCallback(
                            selector,
                            routeCallback,
                            MediaRouter.CALLBACK_FLAG_PERFORM_ACTIVE_SCAN
                        )
                        mainHandler.postDelayed({
                            try {
                                router.removeCallback(routeCallback)
                                router.addCallback(
                                    selector,
                                    routeCallback,
                                    MediaRouter.CALLBACK_FLAG_REQUEST_DISCOVERY
                                )
                            } catch (_: Throwable) {
                            }
                        }, 4000L)
                    }
                    result.success(serializeRoutes())
                }
            }

            "getState" -> result.success(buildSessionStateMap())

            "connect" -> {
                val routeId = call.argument<String>("routeId")
                mainHandler.post {
                    val route = mediaRouter?.routes?.firstOrNull { it.id == routeId }
                    if (route != null) {
                        mediaRouter?.selectRoute(route)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
            }

            "disconnect" -> {
                mainHandler.post {
                    try {
                        castContext?.sessionManager?.endCurrentSession(true)
                    } catch (_: Throwable) {
                    }
                    detachSession()
                    emitSessionState()
                    result.success(null)
                }
            }

            "loadQueue" -> {
                val rawTracks = call.argument<List<Map<*, *>>>("tracks") ?: emptyList()
                val startIndex = (call.argument<Number>("startIndex")?.toInt() ?: 0)
                    .coerceIn(0, (rawTracks.size - 1).coerceAtLeast(0))
                val posMs = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)

                mainHandler.post {
                    pendingQueueLoadRunnable?.let { mainHandler.removeCallbacks(it) }
                    if (rawTracks.isEmpty()) {
                        result.success(false)
                        return@post
                    }
                    // Debounce rapid loadQueue calls so overlapping Cast queueLoads never collide (statusCode=2001)
                    val task = Runnable {
                        val client = attachedClient ?: activeSession?.remoteMediaClient ?: return@Runnable
                        pendingResumeMs = if (posMs > 10000L) posMs else null
                        val windowStart = (startIndex - 5).coerceAtLeast(0)
                        val windowEnd = (windowStart + 25).coerceAtMost(rawTracks.size)
                        val slice = rawTracks.subList(windowStart, windowEnd)
                        val localStart = (startIndex - windowStart).coerceIn(0, slice.size - 1)

                        if (slice.size == 1) {
                            val info = buildMediaInfo(slice[0])
                            val req = MediaLoadRequestData.Builder()
                                .setMediaInfo(info)
                                .setAutoplay(true)
                                .setCurrentTime(posMs)
                                .build()
                            client.load(req).setResultCallback { r ->
                                if (!r.status.isSuccess) {
                                    Log.w("CastBridge", "Cast load failed: ${r.status.statusCode} ${r.status.statusMessage}")
                                }
                            }
                        } else {
                            val queueItems = slice.map { trackMap ->
                                MediaQueueItem.Builder(buildMediaInfo(trackMap))
                                    .setAutoplay(true)
                                    .setPreloadTime(10.0)
                                    .build()
                            }.toTypedArray()
                            client.queueLoad(
                                queueItems,
                                localStart,
                                MediaStatus.REPEAT_MODE_REPEAT_OFF,
                                posMs,
                                null
                            ).setResultCallback { r ->
                                if (!r.status.isSuccess) {
                                    Log.w("CastBridge", "Cast queueLoad failed: ${r.status.statusCode} ${r.status.statusMessage}")
                                }
                            }
                        }
                    }
                    pendingQueueLoadRunnable = task
                    mainHandler.postDelayed(task, 260L)
                    result.success(true)
                }
            }

            "jumpToTrackId" -> {
                val trackId = call.argument<String>("trackId")
                mainHandler.post {
                    val client = attachedClient ?: activeSession?.remoteMediaClient
                    val items = client?.mediaStatus?.queueItems
                    val match = if (!trackId.isNullOrEmpty() && !items.isNullOrEmpty()) {
                        items.firstOrNull {
                            it.media?.customData?.optString("trackId", "") == trackId
                        }
                    } else {
                        null
                    }
                    if (client != null && match != null) {
                        pendingQueueLoadRunnable?.let { mainHandler.removeCallbacks(it) }
                        pendingQueueLoadRunnable = null
                        client.queueJumpToItem(match.itemId, null)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
            }

            "play" -> {
                mainHandler.post {
                    (attachedClient ?: activeSession?.remoteMediaClient)?.play()
                    result.success(null)
                }
            }

            "pause" -> {
                mainHandler.post {
                    (attachedClient ?: activeSession?.remoteMediaClient)?.pause()
                    result.success(null)
                }
            }

            "seekTo" -> {
                val posMs = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                mainHandler.post {
                    (attachedClient ?: activeSession?.remoteMediaClient)?.seek(
                        MediaSeekOptions.Builder().setPosition(posMs).build()
                    )
                    result.success(null)
                }
            }

            "setVolume" -> {
                val level = (call.argument<Number>("level")?.toDouble() ?: 0.5).coerceIn(0.0, 1.0)
                mainHandler.post {
                    try {
                        activeSession?.volume = level
                    } catch (_: Throwable) {
                    }
                    emitSessionState()
                    result.success(null)
                }
            }

            "insertTrack" -> {
                val trackMap = call.argument<Map<*, *>>("track")
                val beforeTrackId = call.argument<String>("beforeTrackId")
                mainHandler.post {
                    val client = attachedClient ?: activeSession?.remoteMediaClient
                    if (client == null || trackMap == null) {
                        result.success(false)
                        return@post
                    }
                    val item = MediaQueueItem.Builder(buildMediaInfo(trackMap))
                        .setAutoplay(true)
                        .setPreloadTime(10.0)
                        .build()
                    val items = client.mediaStatus?.queueItems
                    val beforeId = if (!beforeTrackId.isNullOrEmpty() && !items.isNullOrEmpty()) {
                        items.firstOrNull {
                            it.media?.customData?.optString("trackId", "") == beforeTrackId
                        }?.itemId ?: MediaQueueItem.INVALID_ITEM_ID
                    } else {
                        MediaQueueItem.INVALID_ITEM_ID
                    }
                    client.queueInsertItems(arrayOf(item), beforeId, null)
                    result.success(true)
                }
            }

            "removeTrack" -> {
                val trackId = call.argument<String>("trackId")
                mainHandler.post {
                    val client = attachedClient ?: activeSession?.remoteMediaClient
                    val items = client?.mediaStatus?.queueItems
                    val match = if (!trackId.isNullOrEmpty() && !items.isNullOrEmpty()) {
                        items.firstOrNull {
                            it.media?.customData?.optString("trackId", "") == trackId
                        }
                    } else {
                        null
                    }
                    if (client != null && match != null) {
                        client.queueRemoveItems(intArrayOf(match.itemId), null)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
            }

            "moveTrack" -> {
                val trackId = call.argument<String>("trackId")
                val beforeTrackId = call.argument<String>("beforeTrackId")
                mainHandler.post {
                    val client = attachedClient ?: activeSession?.remoteMediaClient
                    val items = client?.mediaStatus?.queueItems
                    val match = if (!trackId.isNullOrEmpty() && !items.isNullOrEmpty()) {
                        items.firstOrNull {
                            it.media?.customData?.optString("trackId", "") == trackId
                        }
                    } else {
                        null
                    }
                    if (client != null && match != null) {
                        val beforeId = if (!beforeTrackId.isNullOrEmpty() && !items.isNullOrEmpty()) {
                            items.firstOrNull {
                                it.media?.customData?.optString("trackId", "") == beforeTrackId
                            }?.itemId ?: MediaQueueItem.INVALID_ITEM_ID
                        } else {
                            MediaQueueItem.INVALID_ITEM_ID
                        }
                        client.queueReorderItems(intArrayOf(match.itemId), beforeId, null)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
            }

            "setRepeatMode" -> {
                val mode = call.argument<String>("mode") ?: "off"
                mainHandler.post {
                    val client = attachedClient ?: activeSession?.remoteMediaClient
                    val repeat = when (mode) {
                        "one" -> MediaStatus.REPEAT_MODE_REPEAT_SINGLE
                        "all" -> MediaStatus.REPEAT_MODE_REPEAT_ALL
                        else -> MediaStatus.REPEAT_MODE_REPEAT_OFF
                    }
                    client?.queueSetRepeatMode(repeat, null)
                    result.success(null)
                }
            }

            else -> result.notImplemented()
        }
    }
}
