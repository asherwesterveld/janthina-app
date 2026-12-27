package app.janthina.player

import android.content.Context
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.support.v4.media.session.MediaSessionCompat
import android.util.Log
import android.view.KeyEvent
import androidx.mediarouter.media.MediaRouteSelector
import androidx.mediarouter.media.MediaRouter
import androidx.mediarouter.media.MediaRouterParams
import com.google.android.gms.cast.Cast
import com.google.android.gms.cast.CastMediaControlIntent
import com.google.android.gms.cast.MediaSeekOptions
import com.google.android.gms.cast.MediaStatus
import com.google.android.gms.cast.framework.CastContext
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.SessionManagerListener
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import com.ryanheise.audioservice.AudioServiceRebinder
import java.util.concurrent.Executors

internal object CastSessionController {
    val mainHandler = Handler(Looper.getMainLooper())

    var appContext: Context? = null
    var castContext: CastContext? = null
    var mediaRouter: MediaRouter? = null
    var routeSelector: MediaRouteSelector? = null
    var activeSession: CastSession? = null
    var attachedClient: RemoteMediaClient? = null
    private var initialized = false
    private var boundSessionToken: MediaSessionCompat.Token? = null
    var pendingResumeMs: Long? = null
    var pendingPlaybackRate: Double? = null
    var pendingQueueLoadRunnable: Runnable? = null
    private var pendingInitialStatusRunnable: Runnable? = null
    private var awaitingInitialStatus = false
    private var lastPlayerState: Int = MediaStatus.PLAYER_STATE_UNKNOWN

    val routeCallback = object : MediaRouter.Callback() {
        override fun onRouteAdded(router: MediaRouter, route: MediaRouter.RouteInfo) = emitDevices()
        override fun onRouteRemoved(router: MediaRouter, route: MediaRouter.RouteInfo) = emitDevices()
        override fun onRouteChanged(router: MediaRouter, route: MediaRouter.RouteInfo) = emitDevices()
        override fun onRouteSelected(router: MediaRouter, route: MediaRouter.RouteInfo, reason: Int) = emitDevices()
        override fun onRouteUnselected(router: MediaRouter, route: MediaRouter.RouteInfo, reason: Int) = emitDevices()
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

            // Speaker-first adoption: if we just connected, adopt whatever the speaker is playing.
            if (awaitingInitialStatus) {
                awaitingInitialStatus = false
                if (maybeEmitAdoptedMedia(client)) {
                    emitSessionState()
                    lastPlayerState = playerState
                    return
                } else {
                    CastBridge.invokeDart("onSpeakerIdle", null)
                }
            }

            // Only issue fallback seek if receiver genuinely ignored currentTime and started near 0:00.
            val pending = pendingResumeMs
            if (pending != null && playerState == MediaStatus.PLAYER_STATE_PLAYING) {
                pendingResumeMs = null
                val cur = client.approximateStreamPosition
                if (cur < 3000L && pending > 10000L) {
                    client.seek(MediaSeekOptions.Builder().setPosition(pending).build())
                }
            }

            val pendingRate = pendingPlaybackRate
            if (pendingRate != null && playerState == MediaStatus.PLAYER_STATE_PLAYING) {
                pendingPlaybackRate = null
                try {
                    client.setPlaybackRate(pendingRate.coerceIn(0.5, 2.0), null)
                } catch (_: Throwable) {
                }
            }

            emitSessionState()

            if (playerState == MediaStatus.PLAYER_STATE_IDLE &&
                idleReason == MediaStatus.IDLE_REASON_FINISHED &&
                lastPlayerState != MediaStatus.PLAYER_STATE_IDLE
            ) {
                CastBridge.invokeDart("onTrackFinished", null)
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
            Log.w("CastBridge", "Cast session suspended: reason=$reason")
        }
    }

    fun ensureInitialized() {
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
                router.routerParams = MediaRouterParams.Builder()
                    .setOutputSwitcherEnabled(true)
                    .setTransferToLocalEnabled(true)
                    .build()
                router.addCallback(
                    selector,
                    routeCallback,
                    MediaRouter.CALLBACK_FLAG_REQUEST_DISCOVERY
                )
                syncMediaRouterSession()

                val initExecutor = Executors.newSingleThreadExecutor()
                CastContext.getSharedInstance(ctx, initExecutor)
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
                    .addOnCompleteListener {
                        initExecutor.shutdown()
                    }
            } catch (_: Throwable) {
            }
        }
    }

    fun syncMediaRouterSession() {
        val router = mediaRouter ?: return
        try {
            val ms = AudioServiceRebinder.getMediaSession() ?: return
            val token = ms.sessionToken
            if (token == boundSessionToken) return
            boundSessionToken = token
            router.setMediaSessionCompat(ms)
        } catch (_: Throwable) {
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
                val ms = AudioServiceRebinder.getMediaSession()
                if (ms != null) {
                    ms.controller.adjustVolume(direction, AudioManager.FLAG_SHOW_UI)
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

    private fun attachSession(session: CastSession) {
        detachSession()
        activeSession = session
        try {
            session.addCastListener(castVolumeListener)
        } catch (_: Throwable) {
        }
        try {
            session.setMessageReceivedCallbacks("urn:x-cast:app.janthina.cast") { _, namespace, message ->
                CastBridge.invokeDart(
                    "onCustomMessage",
                    hashMapOf(
                        "namespace" to namespace,
                        "payload" to message,
                    ),
                )
            }
        } catch (_: Throwable) {
        }
        syncMediaRouterSession()
        val client = session.remoteMediaClient
        attachedClient = client
        if (client != null) {
            client.registerCallback(remoteMediaCallback)
            client.addProgressListener(progressListener, 1000L)
            awaitingInitialStatus = true
            client.requestStatus()
            val initialStatusTask = Runnable {
                pendingInitialStatusRunnable = null
                if (awaitingInitialStatus && attachedClient == client) {
                    awaitingInitialStatus = false
                    if (!maybeEmitAdoptedMedia(client)) {
                        CastBridge.invokeDart("onSpeakerIdle", null)
                    }
                }
            }
            pendingInitialStatusRunnable = initialStatusTask
            mainHandler.postDelayed(initialStatusTask, 1400L)
        }
        emitSessionState()
        emitDevices()
    }

    fun detachSession() {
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
                s.removeMessageReceivedCallbacks("urn:x-cast:app.janthina.cast")
            } catch (_: Throwable) {
            }
            try {
                s.removeCastListener(castVolumeListener)
            } catch (_: Throwable) {
            }
        }
        activeSession = null
        pendingResumeMs = null
        pendingPlaybackRate = null
        pendingQueueLoadRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingQueueLoadRunnable = null
        pendingInitialStatusRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingInitialStatusRunnable = null
        awaitingInitialStatus = false
        lastPlayerState = MediaStatus.PLAYER_STATE_UNKNOWN
        AudioServiceRebinder.rebindListener()
        syncMediaRouterSession()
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
        val payload = CastQueueMapper.serializeMediaInfo(info)
        payload["positionMs"] = client.approximateStreamPosition.coerceAtLeast(0L)
        payload["isPlaying"] = (pState == MediaStatus.PLAYER_STATE_PLAYING)

        val qItems = status.queueItems
        if (!qItems.isNullOrEmpty()) {
            val serializedQueue = qItems.mapNotNull { qi ->
                qi.media?.let { CastQueueMapper.serializeMediaInfo(it) }
            }
            if (serializedQueue.isNotEmpty()) {
                payload["queue"] = serializedQueue
            }
        }
        CastBridge.invokeDart("onRemoteMediaAdopted", payload)
        return true
    }

    fun emitDevices() {
        CastBridge.invokeDart(
            "onDevicesChanged",
            CastQueueMapper.serializeRoutes(mediaRouter, routeSelector),
        )
    }

    fun emitSessionState(
        overridePosMs: Long? = null,
        overrideDurMs: Long? = null,
    ) {
        CastBridge.invokeDart(
            "onSessionStateChanged",
            CastQueueMapper.buildSessionStateMap(
                activeSession,
                attachedClient,
                overridePosMs,
                overrideDurMs,
            ),
        )
    }
}
