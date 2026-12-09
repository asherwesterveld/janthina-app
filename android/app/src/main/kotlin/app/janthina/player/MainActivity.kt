package app.janthina.player

import android.os.Handler
import android.os.Looper
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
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
                    this,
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

    companion object {
        @Volatile
        private var widgetChannel: MethodChannel? = null

        fun sendWidgetCommand(method: String) {
            Handler(Looper.getMainLooper()).post {
                widgetChannel?.invokeMethod(method, null)
            }
        }
    }
}
