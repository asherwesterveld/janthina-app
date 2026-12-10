package app.janthina.player

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.mediarouter.media.MediaRouteSelector
import androidx.mediarouter.media.MediaRouter
import com.google.android.gms.cast.Cast
import com.google.android.gms.cast.CastMediaControlIntent
import com.google.android.gms.cast.MediaInfo
import com.google.android.gms.cast.MediaLoadRequestData
import com.google.android.gms.cast.MediaMetadata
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
import java.util.concurrent.Executors

object CastBridge {
    private const val CHANNEL_NAME = "app.janthina.player/cast"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val channels = mutableListOf<MethodChannel>()

    private var appContext: Context? = null
    private var castContext: CastContext? = null
    private var mediaRouter: MediaRouter? = null
    private var routeSelector: MediaRouteSelector? = null
    private var activeSession: CastSession? = null
    private var attachedClient: RemoteMediaClient? = null
    private var initialized = false
    private var pendingResumeMs: Long? = null
    private var lastIdleReason: Int = MediaStatus.IDLE_REASON_NONE
    private var lastPlayerState: Int = MediaStatus.PLAYER_STATE_UNKNOWN

    private val routeCallback = object : MediaRouter.Callback() {
        override fun onRouteAdded(router: MediaRouter, route: MediaRouter.RouteInfo) {
            emitDevices()
        }

        override fun onRouteRemoved(router: MediaRouter, route: MediaRouter.RouteInfo) {
            emitDevices()
        }

        override fun onRouteChanged(router: MediaRouter, route: MediaRouter.RouteInfo) {
            emitDevices()
        }

        override fun onRouteSelected(router: MediaRouter, route: MediaRouter.RouteInfo, reason: Int) {
            emitDevices()
        }

        override fun onRouteUnselected(router: MediaRouter, route: MediaRouter.RouteInfo, reason: Int) {
            emitDevices()
        }
    }

    private val castVolumeListener = object : Cast.Listener() {
        override fun onVolumeChanged() {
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

            // Ensure audiobook/podcast resume position if receiver started at 0
            val pending = pendingResumeMs
            if (pending != null && playerState == MediaStatus.PLAYER_STATE_PLAYING) {
                pendingResumeMs = null
                val cur = client.approximateStreamPosition
                if (kotlin.math.abs(cur - pending) > 5000L) {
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
            lastIdleReason = idleReason
        }

        override fun onMetadataUpdated() {
            emitSessionState()
        }
    }

    private val sessionListener = object : SessionManagerListener<CastSession> {
        override fun onSessionStarting(session: CastSession) {}

        override fun onSessionStarted(session: CastSession, sessionId: String) {
            attachSession(session, checkAdopt = true)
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
            attachSession(session, checkAdopt = true)
        }

        override fun onSessionResumeFailed(session: CastSession, error: Int) {
            detachSession()
            emitSessionState()
        }

        override fun onSessionSuspended(session: CastSession, reason: Int) {
            emitSessionState()
        }
    }

    fun attach(context: Context, engine: FlutterEngine) {
        appContext = context.applicationContext
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler { call, result -> handleCall(call, result) }
        channels.add(channel)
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
                            CastMediaControlIntent.DEFAULT_MEDIA_RECEIVER_APPLICATION_ID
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
                                attachSession(existing, checkAdopt = true)
                            }
                            emitDevices()
                        }
                    }
            } catch (_: Throwable) {
            }
        }
    }

    private fun attachSession(session: CastSession, checkAdopt: Boolean) {
        detachSession()
        activeSession = session
        try {
            session.addCastListener(castVolumeListener)
        } catch (_: Throwable) {
        }
        val client = session.remoteMediaClient
        attachedClient = client
        if (client != null) {
            client.registerCallback(remoteMediaCallback)
            client.addProgressListener(progressListener, 1000L)
            if (checkAdopt) {
                maybeEmitAdoptedMedia(client)
            }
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
        lastPlayerState = MediaStatus.PLAYER_STATE_UNKNOWN
        lastIdleReason = MediaStatus.IDLE_REASON_NONE
    }

    private fun maybeEmitAdoptedMedia(client: RemoteMediaClient) {
        val status = client.mediaStatus ?: return
        val pState = status.playerState
        if (pState != MediaStatus.PLAYER_STATE_PLAYING &&
            pState != MediaStatus.PLAYER_STATE_PAUSED &&
            pState != MediaStatus.PLAYER_STATE_BUFFERING
        ) {
            return
        }
        val info = status.mediaInfo ?: return
        val meta = info.metadata
        val custom = info.customData
        val artUrl = meta?.images?.firstOrNull()?.url?.toString()
        val payload = hashMapOf<String, Any?>(
            "contentId" to info.contentId,
            "title" to (meta?.getString(MediaMetadata.KEY_TITLE) ?: "Casting"),
            "artist" to (meta?.getString(MediaMetadata.KEY_ARTIST)
                ?: meta?.getString(MediaMetadata.KEY_SUBTITLE) ?: ""),
            "album" to meta?.getString(MediaMetadata.KEY_ALBUM_TITLE),
            "artworkUrl" to artUrl,
            "durationMs" to info.streamDuration,
            "positionMs" to client.approximateStreamPosition,
            "isPlaying" to (pState == MediaStatus.PLAYER_STATE_PLAYING),
            "trackId" to custom?.optString("trackId", "")?.takeIf { it.isNotEmpty() },
            "albumId" to custom?.optString("albumId", "")?.takeIf { it.isNotEmpty() },
            "artistId" to custom?.optString("artistId", "")?.takeIf { it.isNotEmpty() },
            "kind" to custom?.optString("kind", "")?.takeIf { it.isNotEmpty() }
        )
        invokeDart("onRemoteMediaAdopted", payload)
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
            "durationMs" to durMs.coerceAtLeast(0L)
        )
    }

    private fun emitDevices() {
        invokeDart("onDevicesChanged", serializeRoutes())
    }

    private fun emitSessionState(
        overridePosMs: Long? = null,
        overrideDurMs: Long? = null
    ) {
        invokeDart("onSessionStateChanged", buildSessionStateMap(overridePosMs, overrideDurMs))
    }

    private fun invokeDart(method: String, args: Any?) {
        mainHandler.post {
            for (ch in channels) {
                try {
                    ch.invokeMethod(method, args)
                } catch (_: Throwable) {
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
                        // Drop back to passive discovery after 4s to save battery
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

            "getState" -> {
                result.success(buildSessionStateMap())
            }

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

            "loadTrack" -> {
                val url = call.argument<String>("url") ?: ""
                val title = call.argument<String>("title") ?: "Track"
                val artist = call.argument<String>("artist") ?: ""
                val album = call.argument<String>("album")
                val artworkUrl = call.argument<String>("artworkUrl")
                val posMs = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
                val trackId = call.argument<String>("trackId")
                val albumId = call.argument<String>("albumId")
                val artistId = call.argument<String>("artistId")
                val kind = call.argument<String>("kind")

                mainHandler.post {
                    val client = attachedClient ?: activeSession?.remoteMediaClient
                    if (client == null || url.isEmpty()) {
                        result.success(false)
                        return@post
                    }
                    pendingResumeMs = if (posMs > 2000L) posMs else null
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
                    val info = MediaInfo.Builder(url)
                        .setStreamType(MediaInfo.STREAM_TYPE_BUFFERED)
                        .setContentType("audio/mpeg")
                        .setMetadata(meta)
                        .setCustomData(custom)
                        .build()
                    val request = MediaLoadRequestData.Builder()
                        .setMediaInfo(info)
                        .setAutoplay(true)
                        .setCurrentTime(posMs)
                        .build()
                    client.load(request)
                    result.success(true)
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

            else -> result.notImplemented()
        }
    }
}
