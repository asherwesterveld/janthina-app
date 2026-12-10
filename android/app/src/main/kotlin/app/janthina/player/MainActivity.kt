package app.janthina.player

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.session.MediaSession
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        attachWidgetChannel(this, flutterEngine)
        // Also attach to AudioService's shared FlutterEngine if different
        val serviceEngine = AudioServicePlugin.getFlutterEngine(this)
        if (serviceEngine != null && serviceEngine != flutterEngine) {
            attachWidgetChannel(this, serviceEngine)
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
                when (call.method) {
                    "updateWidget" -> {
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
                    }
                    "setRemoteMediaDevice" -> {
                        val deviceName = call.argument<String>("deviceName")
                        updateMediaNotificationRemoteDevice(appCtx, deviceName)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        private fun updateMediaNotificationRemoteDevice(
            appCtx: Context,
            deviceName: String?
        ) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
            Handler(Looper.getMainLooper()).postDelayed({
                try {
                    val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    val active = nm.activeNotifications.firstOrNull { it.id == 1124 }?.notification
                        ?: return@postDelayed
                    val token = active.extras?.getParcelable(
                        Notification.EXTRA_MEDIA_SESSION,
                        MediaSession.Token::class.java
                    ) ?: return@postDelayed
                    val builder = Notification.Builder.recoverBuilder(appCtx, active)
                    val style = Notification.MediaStyle().setMediaSession(token)
                    if (!deviceName.isNullOrBlank()) {
                        val openIntent = PendingIntent.getActivity(
                            appCtx,
                            0,
                            Intent(appCtx, MainActivity::class.java).apply {
                                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_NEW_TASK)
                            },
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                        style.setRemotePlaybackInfo(
                            deviceName,
                            R.drawable.ic_cast_notification,
                            openIntent
                        )
                    }
                    builder.setStyle(style)
                    nm.notify(1124, builder.build())
                } catch (_: Throwable) {
                }
            }, 140L)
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
