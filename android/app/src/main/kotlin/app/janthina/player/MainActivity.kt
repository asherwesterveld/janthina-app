package app.janthina.player

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun onResume() {
        super.onResume()
        com.ryanheise.audioservice.AudioServiceRebinder.rebindListener()
        CastBridge.syncMediaRouterSession()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (CastBridge.handleVolumeKey(event)) return true
        return super.dispatchKeyEvent(event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        attachWidgetChannel(this, flutterEngine)
        CastBridge.attach(this, flutterEngine)
        // Also attach to AudioService's shared FlutterEngine if different
        val serviceEngine = AudioServicePlugin.getFlutterEngine(this)
        if (serviceEngine != null && serviceEngine != flutterEngine) {
            attachWidgetChannel(this, serviceEngine)
            CastBridge.attach(this, serviceEngine)
        }
    }

    companion object {
        @Volatile
        private var widgetChannel: MethodChannel? = null

        private fun attachWidgetChannel(context: Context, engine: FlutterEngine) {
            val appCtx = context.applicationContext
            val channel = MethodChannel(
                engine.dartExecutor.binaryMessenger,
                "app.janthina.player/widget"
            )
            widgetChannel = channel
            channel.setMethodCallHandler { call, result ->
                if (call.method == "updateWidget") {
                    val title = call.argument<String>("title") ?: "Janthina"
                    val artist = call.argument<String>("artist") ?: ""
                    val artworkUrl = call.argument<String>("artworkUrl") ?: ""
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    val isFavorite = call.argument<Boolean>("isFavorite") ?: false
                    JanthinaWidgetProvider.updateWidgetState(
                        appCtx,
                        title,
                        artist,
                        artworkUrl,
                        isPlaying,
                        isFavorite
                    )
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        }

        fun sendWidgetCommand(context: Context, method: String) {
            val ch = widgetChannel
            if (ch != null) {
                Handler(Looper.getMainLooper()).post {
                    ch.invokeMethod(method, null)
                }
            } else {
                val launch = Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(launch)
            }
        }
    }
}
