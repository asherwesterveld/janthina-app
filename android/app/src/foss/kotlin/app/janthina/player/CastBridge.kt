package app.janthina.player

import android.content.Context
import android.view.KeyEvent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

object CastBridge {
    private const val CHANNEL_NAME = "app.janthina.player/cast"

    fun handleVolumeKey(event: KeyEvent): Boolean = false

    fun attach(context: Context, engine: FlutterEngine) {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler { call, result -> handleCall(call, result) }
    }

    fun syncMediaRouterSession() {}

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isSupported" -> result.success(false)
            "scanDevices" -> result.success(emptyList<Map<String, Any?>>())
            "getState" -> result.success(
                hashMapOf<String, Any?>(
                    "supported" to false,
                    "connected" to false,
                    "connecting" to false,
                    "routes" to emptyList<Map<String, Any?>>(),
                    "isPlaying" to false,
                    "isBuffering" to false,
                    "positionMs" to 0L,
                    "durationMs" to 0L,
                    "volume" to 0.6,
                )
            )
            "syncMediaRouter",
            "disconnect",
            "play",
            "pause",
            "setVolume",
            "setRepeatMode" -> result.success(null)
            "connect",
            "loadQueue",
            "jumpToTrackId",
            "seekTo",
            "insertTrack",
            "removeTrack",
            "moveTrack",
            "replaceUpcoming",
            "sendCustomMessage" -> result.success(false)
            "setPlaybackRate" -> result.success(true)
            else -> result.notImplemented()
        }
    }
}
