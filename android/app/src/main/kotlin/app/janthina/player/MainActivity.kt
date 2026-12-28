package app.janthina.player

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent
import android.view.WindowManager
import androidx.core.view.WindowCompat
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes = window.attributes.apply {
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            }
        }
        super.onCreate(savedInstanceState)
    }

    override fun onResume() {
        super.onResume()
        com.ryanheise.audioservice.AudioServiceRebinder.rebindListener()
        CastBridge.syncMediaRouterSession()
        AdSkipBridge.ensureNotificationPermission(this)
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (CastBridge.handleVolumeKey(event)) return true
        return super.dispatchKeyEvent(event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        attachWidgetChannel(this, flutterEngine)
        CastBridge.attach(this, flutterEngine)
        AdSkipBridge.attach(this, flutterEngine)
        AdSkipBridge.attachActivity(this)
        // Also attach to AudioService's shared FlutterEngine if different
        val serviceEngine = AudioServicePlugin.getFlutterEngine(this)
        if (serviceEngine != null && serviceEngine != flutterEngine) {
            attachWidgetChannel(this, serviceEngine)
            CastBridge.attach(this, serviceEngine)
            AdSkipBridge.attach(this, serviceEngine)
        }
    }

    override fun onDestroy() {
        AdSkipBridge.detachActivity(this)
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (AdSkipBridge.onRequestPermissionsResult(requestCode, grantResults)) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    companion object {
        @Volatile
        private var widgetChannel: MethodChannel? = null
        @Volatile
        private var pendingCommand: Pair<String, Any?>? = null

        private fun attachWidgetChannel(context: Context, engine: FlutterEngine) {
            val appCtx = context.applicationContext
            val channel = MethodChannel(
                engine.dartExecutor.binaryMessenger,
                "app.janthina.player/widget"
            )
            widgetChannel = channel
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateWidget" -> {
                        val title = call.argument<String>("title") ?: "Janthina"
                        val artist = call.argument<String>("artist") ?: ""
                        val artworkUrl = call.argument<String>("artworkUrl") ?: ""
                        val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                        val isFavorite = call.argument<Boolean>("isFavorite") ?: false
                        val isLongForm = call.argument<Boolean>("isLongForm") ?: false
                        JanthinaWidgetProvider.updateWidgetState(
                            appCtx,
                            title,
                            artist,
                            artworkUrl,
                            isPlaying,
                            isFavorite,
                            isLongForm
                        )
                        result.success(null)
                    }
                    "updateWidgetTiles" -> {
                        @Suppress("UNCHECKED_CAST")
                        val tiles = (call.argument<List<Map<String, Any?>>>("tiles")) ?: emptyList()
                        JanthinaWidgetProvider.updateWidgetTiles(appCtx, tiles)
                        result.success(null)
                    }
                    "consumePendingCommand" -> {
                        val pending = pendingCommand
                        pendingCommand = null
                        if (pending != null) {
                            result.success(hashMapOf("method" to pending.first, "args" to pending.second))
                        } else {
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }

        fun sendWidgetCommand(
            context: Context,
            method: String,
            args: Any? = null,
            bringToFront: Boolean = false
        ) {
            val ch = widgetChannel
            if (bringToFront) {
                val launch = Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                }
                context.startActivity(launch)
            }
            if (ch != null) {
                Handler(Looper.getMainLooper()).post {
                    ch.invokeMethod(method, args)
                }
            } else {
                pendingCommand = Pair(method, args)
                if (!bringToFront) {
                    val launch = Intent(context, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    }
                    context.startActivity(launch)
                }
            }
        }
    }
}
