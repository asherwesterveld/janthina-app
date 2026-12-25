package app.janthina.player

import android.util.Log
import androidx.mediarouter.media.MediaRouter
import com.google.android.gms.cast.MediaQueueItem
import com.google.android.gms.cast.MediaSeekOptions
import com.google.android.gms.cast.MediaStatus
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal object CastRemoteControls {
    private val mainHandler get() = CastSessionController.mainHandler

    private fun currentClient(): RemoteMediaClient? =
        CastSessionController.attachedClient ?: CastSessionController.activeSession?.remoteMediaClient

    fun scanDevices(result: MethodChannel.Result) {
        mainHandler.post {
            val router = CastSessionController.mediaRouter
            val selector = CastSessionController.routeSelector
            if (router != null && selector != null) {
                router.removeCallback(CastSessionController.routeCallback)
                router.addCallback(
                    selector,
                    CastSessionController.routeCallback,
                    MediaRouter.CALLBACK_FLAG_PERFORM_ACTIVE_SCAN
                )
                mainHandler.postDelayed({
                    try {
                        router.removeCallback(CastSessionController.routeCallback)
                        router.addCallback(
                            selector,
                            CastSessionController.routeCallback,
                            MediaRouter.CALLBACK_FLAG_REQUEST_DISCOVERY
                        )
                    } catch (_: Throwable) {
                    }
                }, 4000L)
            }
            result.success(CastQueueMapper.serializeRoutes(router, selector))
        }
    }

    fun connect(routeId: String?, result: MethodChannel.Result) {
        mainHandler.post {
            val router = CastSessionController.mediaRouter
            val route = router?.routes?.firstOrNull { it.id == routeId }
            if (route != null) {
                router.selectRoute(route)
                result.success(true)
            } else {
                result.success(false)
            }
        }
    }

    fun disconnect(result: MethodChannel.Result) {
        mainHandler.post {
            try {
                CastSessionController.castContext?.sessionManager?.endCurrentSession(true)
                CastSessionController.mediaRouter?.unselect(MediaRouter.UNSELECT_REASON_STOPPED)
            } catch (_: Throwable) {
            }
            CastSessionController.detachSession()
            CastSessionController.emitSessionState()
            result.success(null)
        }
    }

    fun loadQueue(call: MethodCall, result: MethodChannel.Result) {
        val rawTracks = call.argument<List<Map<*, *>>>("tracks") ?: emptyList()
        val startIndex = (call.argument<Number>("startIndex")?.toInt() ?: 0)
            .coerceIn(0, (rawTracks.size - 1).coerceAtLeast(0))
        val posMs = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L)
        val playbackRate = call.argument<Number>("playbackRate")?.toDouble() ?: 1.0

        mainHandler.post {
            CastSessionController.pendingQueueLoadRunnable?.let { mainHandler.removeCallbacks(it) }
            if (rawTracks.isEmpty()) {
                result.success(false)
                return@post
            }
            // Debounce rapid loadQueue calls so overlapping Cast queueLoads never collide (statusCode=2001).
            val task = Runnable {
                val client = currentClient() ?: return@Runnable
                CastSessionController.pendingResumeMs = if (posMs > 10000L) posMs else null
                CastSessionController.pendingPlaybackRate = if (kotlin.math.abs(playbackRate - 1.0) > 0.01) {
                    playbackRate.coerceIn(0.5, 2.0)
                } else {
                    null
                }
                val windowStart = (startIndex - 5).coerceAtLeast(0)
                val windowEnd = (windowStart + 25).coerceAtMost(rawTracks.size)
                val slice = rawTracks.subList(windowStart, windowEnd)
                val localStart = (startIndex - windowStart).coerceIn(0, slice.size - 1)

                val queueItems = slice.map { trackMap ->
                    MediaQueueItem.Builder(CastQueueMapper.buildMediaInfo(trackMap))
                        .setAutoplay(true)
                        .setPreloadTime(5.0)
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
                    } else {
                        CastSessionController.pendingPlaybackRate?.let { rate ->
                            try {
                                client.setPlaybackRate(rate, null)
                            } catch (_: Throwable) {
                            }
                        }
                    }
                }
            }
            CastSessionController.pendingQueueLoadRunnable = task
            mainHandler.postDelayed(task, 260L)
            result.success(true)
        }
    }

    fun jumpToTrackId(trackId: String?, result: MethodChannel.Result) {
        mainHandler.post {
            val client = currentClient()
            val items = client?.mediaStatus?.queueItems
            val match = if (!trackId.isNullOrEmpty() && !items.isNullOrEmpty()) {
                items.firstOrNull {
                    it.media?.customData?.optString("trackId", "") == trackId
                }
            } else {
                null
            }
            if (client != null && match != null) {
                CastSessionController.pendingQueueLoadRunnable?.let { mainHandler.removeCallbacks(it) }
                CastSessionController.pendingQueueLoadRunnable = null
                client.queueJumpToItem(match.itemId, null)
                result.success(true)
            } else {
                result.success(false)
            }
        }
    }

    fun play(result: MethodChannel.Result) {
        mainHandler.post {
            currentClient()?.play()
            result.success(null)
        }
    }

    fun pause(result: MethodChannel.Result) {
        mainHandler.post {
            currentClient()?.pause()
            result.success(null)
        }
    }

    fun seekTo(posMs: Long, result: MethodChannel.Result) {
        mainHandler.post {
            val client = currentClient()
            if (client == null) {
                result.success(false)
                return@post
            }
            try {
                client.seek(MediaSeekOptions.Builder().setPosition(posMs).build())
                    .setResultCallback { response ->
                        result.success(response.status.isSuccess && client === currentClient())
                    }
            } catch (_: Exception) {
                result.success(false)
            }
        }
    }

    fun setVolume(level: Double, result: MethodChannel.Result) {
        mainHandler.post {
            try {
                CastSessionController.activeSession?.volume = level.coerceIn(0.0, 1.0)
            } catch (_: Throwable) {
            }
            CastSessionController.emitSessionState()
            result.success(null)
        }
    }

    fun setPlaybackRate(rate: Double, result: MethodChannel.Result) {
        val castRate = rate.coerceIn(0.5, 2.0)
        mainHandler.post {
            try {
                currentClient()?.setPlaybackRate(castRate, null)
            } catch (_: Throwable) {
            }
            result.success(true)
        }
    }

    fun insertTrack(call: MethodCall, result: MethodChannel.Result) {
        val trackMap = call.argument<Map<*, *>>("track")
        val beforeTrackId = call.argument<String>("beforeTrackId")
        mainHandler.post {
            val client = currentClient()
            if (client == null || trackMap == null) {
                result.success(false)
                return@post
            }
            val item = MediaQueueItem.Builder(CastQueueMapper.buildMediaInfo(trackMap))
                .setAutoplay(true)
                .setPreloadTime(5.0)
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
                .setResultCallback { r ->
                    if (!r.status.isSuccess) {
                        Log.w("CastBridge", "Cast queueInsertItems failed: ${r.status.statusCode} ${r.status.statusMessage}")
                    }
                }
            result.success(true)
        }
    }

    fun removeTrack(trackId: String?, result: MethodChannel.Result) {
        mainHandler.post {
            val client = currentClient()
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
                    .setResultCallback { r ->
                        if (!r.status.isSuccess) {
                            Log.w("CastBridge", "Cast queueRemoveItems failed: ${r.status.statusCode} ${r.status.statusMessage}")
                        }
                    }
                result.success(true)
            } else {
                result.success(false)
            }
        }
    }

    fun moveTrack(call: MethodCall, result: MethodChannel.Result) {
        val trackId = call.argument<String>("trackId")
        val beforeTrackId = call.argument<String>("beforeTrackId")
        val expected = call.argument<List<String>>("expectedIds").orEmpty()
        mainHandler.post {
            val client = currentClient()
            val items = client?.mediaStatus?.queueItems.orEmpty()
            val ids = items.map { it.media?.customData?.optString("trackId", "").orEmpty() }
            // queueLoad sends a window. Never treat a missing anchor as append.
            if (client == null || trackId.isNullOrEmpty() || ids.any { it.isEmpty() } ||
                items.any { it.itemId == MediaQueueItem.INVALID_ITEM_ID } ||
                expected.count { it == trackId } != 1 || ids.count { it == trackId } != 1
            ) {
                result.success(false)
                return@post
            }
            val source = ids.indexOf(trackId)
            val start = expected.indexOf(trackId) - source
            val end = start + ids.size
            if (start < 0 || end > expected.size || expected.subList(start, end) != ids ||
                (beforeTrackId == null && end != expected.size) ||
                (beforeTrackId != null && (beforeTrackId == trackId ||
                    expected.count { it == beforeTrackId } != 1 || !ids.contains(beforeTrackId)))
            ) {
                result.success(false)
                return@post
            }
            val beforeId = if (beforeTrackId == null) {
                MediaQueueItem.INVALID_ITEM_ID
            } else {
                items[ids.indexOf(beforeTrackId)].itemId
            }
            try {
                client.queueReorderItems(intArrayOf(items[source].itemId), beforeId, null)
                    .setResultCallback { r ->
                        result.success(r.status.isSuccess && client === currentClient())
                    }
            } catch (_: RuntimeException) {
                result.success(false)
            }
        }
    }

    fun replaceUpcoming(call: MethodCall, result: MethodChannel.Result) {
        val rawTracks = call.argument<List<Map<*, *>>>("tracks") ?: emptyList()
        mainHandler.post {
            val client = currentClient()
            val status = client?.mediaStatus
            if (client == null || status == null) {
                result.success(false)
                return@post
            }
            val currentItemId = status.currentItemId
            val idsToRemove = (status.queueItems ?: emptyList())
                .map { it.itemId }
                .filter { it != currentItemId }
                .toIntArray()
            val insertUpcoming = {
                if (rawTracks.isEmpty()) {
                    result.success(true)
                } else {
                    val newItems = rawTracks.take(20).map { trackMap ->
                        MediaQueueItem.Builder(CastQueueMapper.buildMediaInfo(trackMap))
                            .setAutoplay(true)
                            .setPreloadTime(5.0)
                            .build()
                    }.toTypedArray()
                    try {
                        client.queueInsertItems(newItems, MediaQueueItem.INVALID_ITEM_ID, null)
                            .setResultCallback { r ->
                                if (!r.status.isSuccess) {
                                    Log.w("CastBridge", "Cast replaceUpcoming insert failed: ${r.status.statusCode} ${r.status.statusMessage}")
                                }
                                result.success(r.status.isSuccess)
                            }
                    } catch (_: RuntimeException) {
                        result.success(false)
                    }
                }
            }
            if (idsToRemove.isNotEmpty()) {
                try {
                    client.queueRemoveItems(idsToRemove, null).setResultCallback { r ->
                        if (!r.status.isSuccess) {
                            Log.w("CastBridge", "Cast replaceUpcoming remove failed: ${r.status.statusCode} ${r.status.statusMessage}")
                            result.success(false)
                        } else {
                            insertUpcoming()
                        }
                    }
                } catch (_: RuntimeException) {
                    result.success(false)
                }
            } else {
                insertUpcoming()
            }
        }
    }

    fun setRepeatMode(mode: String, result: MethodChannel.Result) {
        mainHandler.post {
            val repeat = when (mode) {
                "one" -> MediaStatus.REPEAT_MODE_REPEAT_SINGLE
                "all" -> MediaStatus.REPEAT_MODE_REPEAT_ALL
                else -> MediaStatus.REPEAT_MODE_REPEAT_OFF
            }
            currentClient()?.queueSetRepeatMode(repeat, null)
            result.success(null)
        }
    }

    fun sendCustomMessage(namespace: String, payload: String, result: MethodChannel.Result) {
        mainHandler.post {
            val session = CastSessionController.activeSession
            if (session == null || !session.isConnected || namespace.isEmpty()) {
                result.success(false)
                return@post
            }
            try {
                session.sendMessage(namespace, payload)
                    .setResultCallback { r ->
                        result.success(r.isSuccess)
                    }
            } catch (_: RuntimeException) {
                result.success(false)
            }
        }
    }
}
