package app.janthina.player

import android.content.Context
import android.view.KeyEvent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

object CastBridge {
    private const val CHANNEL_NAME = "app.janthina.player/cast"
    private val channels = mutableMapOf<Int, MethodChannel>()

    fun handleVolumeKey(event: KeyEvent): Boolean =
        CastSessionController.handleVolumeKey(event)

    fun attach(context: Context, engine: FlutterEngine) {
        CastSessionController.appContext = context.applicationContext
        val key = System.identityHashCode(engine)
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler { call, result -> handleCall(call, result) }
        channels[key] = channel
        CastSessionController.ensureInitialized()
    }

    fun syncMediaRouterSession() {
        CastSessionController.syncMediaRouterSession()
    }

    internal fun invokeDart(method: String, args: Any?) {
        CastSessionController.mainHandler.post {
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
        CastSessionController.ensureInitialized()
        when (call.method) {
            "isSupported" -> result.success(true)
            "scanDevices" -> CastRemoteControls.scanDevices(result)
            "getState" -> result.success(
                CastQueueMapper.buildSessionStateMap(
                    CastSessionController.activeSession,
                    CastSessionController.attachedClient,
                )
            )
            "syncMediaRouter" -> {
                CastSessionController.mainHandler.post {
                    syncMediaRouterSession()
                    result.success(null)
                }
            }
            "connect" -> CastRemoteControls.connect(call.argument<String>("routeId"), result)
            "disconnect" -> CastRemoteControls.disconnect(result)
            "loadQueue" -> CastRemoteControls.loadQueue(call, result)
            "jumpToTrackId" -> CastRemoteControls.jumpToTrackId(call.argument<String>("trackId"), result)
            "play" -> CastRemoteControls.play(result)
            "pause" -> CastRemoteControls.pause(result)
            "seekTo" -> CastRemoteControls.seekTo(
                (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0L),
                result,
            )
            "setVolume" -> CastRemoteControls.setVolume(
                call.argument<Number>("level")?.toDouble() ?: 0.5,
                result,
            )
            "setPlaybackRate" -> CastRemoteControls.setPlaybackRate(
                call.argument<Number>("rate")?.toDouble() ?: 1.0,
                result,
            )
            "insertTrack" -> CastRemoteControls.insertTrack(call, result)
            "removeTrack" -> CastRemoteControls.removeTrack(call.argument<String>("trackId"), result)
            "moveTrack" -> CastRemoteControls.moveTrack(call, result)
            "replaceUpcoming" -> CastRemoteControls.replaceUpcoming(call, result)
            "setRepeatMode" -> CastRemoteControls.setRepeatMode(call.argument<String>("mode") ?: "off", result)
            "sendCustomMessage" -> CastRemoteControls.sendCustomMessage(
                call.argument<String>("namespace") ?: "",
                call.argument<String>("payload") ?: "{}",
                result,
            )
            else -> result.notImplemented()
        }
    }
}
