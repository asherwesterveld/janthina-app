package app.janthina.player

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.widget.RemoteViews
import java.net.URL
import java.util.concurrent.Executors

class JanthinaWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId, cachedArt)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_PLAY_PAUSE -> MainActivity.sendWidgetCommand(context, "togglePlayPause")
            ACTION_FAVORITE -> MainActivity.sendWidgetCommand(context, "toggleFavorite")
            ACTION_NEXT -> MainActivity.sendWidgetCommand(context, "skipNext")
        }
    }

    companion object {
        private const val PREFS_NAME = "janthina_widget_prefs"
        const val ACTION_PLAY_PAUSE = "app.janthina.player.WIDGET_PLAY_PAUSE"
        const val ACTION_FAVORITE = "app.janthina.player.WIDGET_FAVORITE"
        const val ACTION_NEXT = "app.janthina.player.WIDGET_NEXT"

        private val executor = Executors.newSingleThreadExecutor()
        @Volatile private var cachedArtUrl: String = ""
        @Volatile private var cachedArt: Bitmap? = null

        private var artGeneration = 0L

        @Synchronized
        fun updateWidgetState(
            context: Context,
            title: String,
            artist: String,
            artworkUrl: String,
            isPlaying: Boolean,
            isFavorite: Boolean
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString("title", title)
                .putString("artist", artist)
                .putString("artworkUrl", artworkUrl)
                .putBoolean("isPlaying", isPlaying)
                .putBoolean("isFavorite", isFavorite)
                .apply()

            val changed = artworkUrl != cachedArtUrl
            if (changed) {
                cachedArtUrl = artworkUrl
                cachedArt = null
                artGeneration++
            }
            refreshAll(context, cachedArt)

            if (artworkUrl.isNotEmpty() && changed) {
                val generation = artGeneration
                executor.execute {
                    try {
                        val stream = URL(artworkUrl).openStream()
                        val raw = BitmapFactory.decodeStream(stream)
                        stream.close()
                        if (raw != null) {
                            val rounded = roundBitmap(raw, 28f)
                            synchronized(this) {
                                if (artGeneration == generation) {
                                    cachedArt = rounded
                                    refreshAll(context, cachedArt)
                                }
                            }
                        }
                    } catch (_: Exception) {
                    }
                }
            }
        }

        private fun refreshAll(context: Context, bitmap: Bitmap?) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, JanthinaWidgetProvider::class.java)
            )
            for (id in ids) {
                updateAppWidget(context, manager, id, bitmap)
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            artBitmap: Bitmap?
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString("title", "Janthina") ?: "Janthina"
            val artist = prefs.getString("artist", "Tap to play music") ?: ""
            val isPlaying = prefs.getBoolean("isPlaying", false)
            val isFavorite = prefs.getBoolean("isFavorite", false)

            val views = RemoteViews(context.packageName, R.layout.janthina_widget)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_artist, artist)
            views.setTextViewText(R.id.widget_btn_play_pause, if (isPlaying) "❚❚" else "▶")
            views.setTextViewText(R.id.widget_btn_favorite, if (isFavorite) "♥" else "♡")

            if (artBitmap != null) {
                views.setImageViewBitmap(R.id.widget_art, artBitmap)
            } else {
                views.setImageViewResource(R.id.widget_art, R.mipmap.ic_launcher_foreground)
            }

            val launchIntent = Intent(context, MainActivity::class.java)
            val openPending = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, openPending)

            val playIntent = Intent(context, JanthinaWidgetProvider::class.java).apply {
                action = ACTION_PLAY_PAUSE
            }
            val playPending = PendingIntent.getBroadcast(
                context,
                1,
                playIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_btn_play_pause, playPending)

            val favIntent = Intent(context, JanthinaWidgetProvider::class.java).apply {
                action = ACTION_FAVORITE
            }
            val favPending = PendingIntent.getBroadcast(
                context,
                2,
                favIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_btn_favorite, favPending)

            val nextIntent = Intent(context, JanthinaWidgetProvider::class.java).apply {
                action = ACTION_NEXT
            }
            val nextPending = PendingIntent.getBroadcast(
                context,
                3,
                nextIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_tile_next, nextPending)
            views.setOnClickPendingIntent(R.id.widget_tile_liked, openPending)
            views.setOnClickPendingIntent(R.id.widget_tile_podcasts, openPending)
            views.setOnClickPendingIntent(R.id.widget_tile_search, openPending)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun roundBitmap(source: Bitmap, radiusPx: Float): Bitmap {
            val size = minOf(source.width, source.height).coerceAtMost(240)
            val scaled = Bitmap.createScaledBitmap(source, size, size, true)
            val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(out)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val rect = Rect(0, 0, size, size)
            canvas.drawRoundRect(RectF(rect), radiusPx, radiusPx, paint)
            paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
            canvas.drawBitmap(scaled, rect, rect, paint)
            return out
        }
    }
}
