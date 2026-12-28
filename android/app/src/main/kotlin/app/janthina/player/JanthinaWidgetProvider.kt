package app.janthina.player

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

class JanthinaWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateAppWidget(context, appWidgetManager, appWidgetId)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_PLAY_PAUSE -> MainActivity.sendWidgetCommand(context, "togglePlayPause")
            ACTION_FAVORITE -> MainActivity.sendWidgetCommand(context, "toggleFavorite")
            ACTION_REWIND_10 -> MainActivity.sendWidgetCommand(context, "rewind10")
            ACTION_NEXT -> MainActivity.sendWidgetCommand(context, "skipNext")
            ACTION_PLAY_TILE -> {
                val index = intent.getIntExtra("tile_index", -1)
                val kind = intent.getStringExtra("tile_kind") ?: ""
                val itemId = intent.getStringExtra("tile_item_id") ?: ""
                val title = intent.getStringExtra("tile_title") ?: ""
                if (itemId.isNotEmpty()) {
                    MainActivity.sendWidgetCommand(
                        context,
                        "playForYouTile",
                        hashMapOf(
                            "index" to index,
                            "kind" to kind,
                            "itemId" to itemId,
                            "title" to title
                        ),
                        bringToFront = true
                    )
                } else {
                    val launch = Intent(context, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    }
                    context.startActivity(launch)
                }
            }
        }
    }

    companion object {
        private const val PREFS_NAME = "janthina_widget_prefs"
        private const val MAX_ROWS = 3
        private const val MAX_COLS = 7
        private const val MAX_TILES = MAX_ROWS * MAX_COLS

        const val ACTION_PLAY_PAUSE = "app.janthina.player.WIDGET_PLAY_PAUSE"
        const val ACTION_FAVORITE = "app.janthina.player.WIDGET_FAVORITE"
        const val ACTION_REWIND_10 = "app.janthina.player.WIDGET_REWIND_10"
        const val ACTION_NEXT = "app.janthina.player.WIDGET_NEXT"
        const val ACTION_PLAY_TILE = "app.janthina.player.WIDGET_PLAY_TILE"

        private val ROW_IDS = intArrayOf(
            R.id.widget_row_1,
            R.id.widget_row_2,
            R.id.widget_row_3
        )

        private val TILE_GRID = arrayOf(
            intArrayOf(
                R.id.widget_tile_r0_c0,
                R.id.widget_tile_r0_c1,
                R.id.widget_tile_r0_c2,
                R.id.widget_tile_r0_c3,
                R.id.widget_tile_r0_c4,
                R.id.widget_tile_r0_c5,
                R.id.widget_tile_r0_c6
            ),
            intArrayOf(
                R.id.widget_tile_r1_c0,
                R.id.widget_tile_r1_c1,
                R.id.widget_tile_r1_c2,
                R.id.widget_tile_r1_c3,
                R.id.widget_tile_r1_c4,
                R.id.widget_tile_r1_c5,
                R.id.widget_tile_r1_c6
            ),
            intArrayOf(
                R.id.widget_tile_r2_c0,
                R.id.widget_tile_r2_c1,
                R.id.widget_tile_r2_c2,
                R.id.widget_tile_r2_c3,
                R.id.widget_tile_r2_c4,
                R.id.widget_tile_r2_c5,
                R.id.widget_tile_r2_c6
            )
        )

        private val executor = Executors.newFixedThreadPool(4)
        @Volatile private var cachedArtUrl: String = ""
        @Volatile private var cachedArt: Bitmap? = null
        @Volatile private var cachedAccentColor: Int = Color.parseColor("#6B5335")
        private val cachedTileArt = ConcurrentHashMap<String, Bitmap>()
        private val cachedMixArt = ConcurrentHashMap<String, Bitmap>()
        private val inFlightTileUrls = ConcurrentHashMap.newKeySet<String>()
        private val failedTileUrls = ConcurrentHashMap.newKeySet<String>()

        private var artGeneration = 0L

        @Synchronized
        fun updateWidgetState(
            context: Context,
            title: String,
            artist: String,
            artworkUrl: String,
            isPlaying: Boolean,
            isFavorite: Boolean,
            isLongForm: Boolean = false
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString("title", title)
                .putString("artist", artist)
                .putString("artworkUrl", artworkUrl)
                .putBoolean("isPlaying", isPlaying)
                .putBoolean("isFavorite", isFavorite)
                .putBoolean("isLongForm", isLongForm)
                .apply()

            val changed = artworkUrl != cachedArtUrl
            if (changed) {
                cachedArtUrl = artworkUrl
                cachedArt = null
                artGeneration++
            }
            refreshAll(context)

            if (artworkUrl.isNotEmpty() && changed) {
                val generation = artGeneration
                executor.execute {
                    var conn: HttpURLConnection? = null
                    var raw: Bitmap? = null
                    try {
                        val url = URL(artworkUrl)
                        val scheme = url.protocol.lowercase()
                        if (scheme != "http" && scheme != "https") return@execute
                        conn = (url.openConnection() as HttpURLConnection).apply {
                            connectTimeout = 5000
                            readTimeout = 8000
                            instanceFollowRedirects = true
                        }
                        if (conn.responseCode in 200..299) {
                            val bytes = conn.inputStream.use { readBoundedBytes(it) }
                            if (bytes != null) {
                                raw = decodeSampledBitmap(bytes, 256)
                            }
                        }
                        val decoded = raw
                        if (decoded != null) {
                            val accent = extractDominantColor(decoded)
                            val rounded = roundBitmap(decoded, 36f, 224)
                            if (decoded !== rounded && !decoded.isRecycled) {
                                decoded.recycle()
                            }
                            synchronized(this) {
                                if (artGeneration == generation) {
                                    cachedArt = rounded
                                    cachedAccentColor = accent
                                    refreshAll(context)
                                }
                            }
                        }
                    } catch (_: Exception) {
                    } finally {
                        try {
                            conn?.disconnect()
                        } catch (_: Exception) {
                        }
                    }
                }
            }
        }

        private fun sha256Hex(input: String): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(input.toByteArray(Charsets.UTF_8))
            val sb = StringBuilder(digest.size * 2)
            for (b in digest) {
                val v = b.toInt() and 0xFF
                if (v < 16) sb.append('0')
                sb.append(Integer.toHexString(v))
            }
            return sb.toString()
        }

        private fun readBoundedBytes(stream: InputStream, maxBytes: Int = 8 * 1024 * 1024): ByteArray? {
            val out = ByteArrayOutputStream()
            val buf = ByteArray(8192)
            var total = 0
            while (true) {
                val read = stream.read(buf)
                if (read < 0) break
                total += read
                if (total > maxBytes) return null
                out.write(buf, 0, read)
            }
            return out.toByteArray()
        }

        private fun calculateInSampleSize(
            width: Int,
            height: Int,
            reqWidth: Int,
            reqHeight: Int
        ): Int {
            var inSampleSize = 1
            if (height > reqHeight || width > reqWidth) {
                val halfHeight = height / 2
                val halfWidth = width / 2
                while ((halfHeight / inSampleSize) >= reqHeight && (halfWidth / inSampleSize) >= reqWidth) {
                    inSampleSize *= 2
                }
            }
            return inSampleSize.coerceAtLeast(1)
        }

        private fun decodeSampledBitmap(bytes: ByteArray, targetSize: Int): Bitmap? {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            val opts = BitmapFactory.Options().apply {
                inSampleSize = calculateInSampleSize(bounds.outWidth, bounds.outHeight, targetSize, targetSize)
            }
            return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
        }

        private fun tileCacheFile(context: Context, url: String): File {
            val dir = File(context.cacheDir, "widget_tiles")
            if (!dir.exists()) dir.mkdirs()
            return File(dir, "${sha256Hex(url)}.png")
        }

        private fun loadTileFromDisk(context: Context, url: String): Bitmap? {
            return try {
                val file = tileCacheFile(context, url)
                if (file.exists() && file.length() > 0L) {
                    BitmapFactory.decodeFile(file.absolutePath)
                } else {
                    null
                }
            } catch (_: Exception) {
                null
            }
        }

        private fun saveTileToDisk(context: Context, url: String, bitmap: Bitmap) {
            try {
                val file = tileCacheFile(context, url)
                FileOutputStream(file).use { out ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                }
            } catch (_: Exception) {
            }
        }

        private fun fetchTileBitmap(context: Context, url: String) {
            if (!inFlightTileUrls.add(url)) return
            executor.execute {
                var conn: HttpURLConnection? = null
                try {
                    val parsed = URL(url)
                    val scheme = parsed.protocol.lowercase()
                    if (scheme != "http" && scheme != "https") return@execute
                    conn = (parsed.openConnection() as HttpURLConnection).apply {
                        connectTimeout = 5000
                        readTimeout = 8000
                        instanceFollowRedirects = true
                    }
                    val code = conn.responseCode
                    if (code == 404 || code == 410) {
                        failedTileUrls.add(url)
                        refreshAll(context)
                        return@execute
                    }
                    if (code in 200..299) {
                        val bytes = conn.inputStream.use { readBoundedBytes(it) }
                        val raw = if (bytes != null) decodeSampledBitmap(bytes, 256) else null
                        if (raw != null) {
                            val rounded = roundBitmap(raw, 32f, 180)
                            if (raw !== rounded && !raw.isRecycled) {
                                raw.recycle()
                            }
                            cachedTileArt[url] = rounded
                            saveTileToDisk(context, url, rounded)
                            failedTileUrls.remove(url)
                            refreshAll(context)
                        }
                    }
                } catch (_: Exception) {
                    // Transient network failure: do NOT blacklist URL.
                } finally {
                    try {
                        conn?.disconnect()
                    } catch (_: Exception) {
                    }
                    inFlightTileUrls.remove(url)
                }
            }
        }

        fun updateWidgetTiles(context: Context, tiles: List<Map<String, Any?>>) {
            failedTileUrls.clear()
            cachedMixArt.clear()
            val arr = JSONArray()
            val urlsToFetch = mutableListOf<String>()
            for (tile in tiles.take(27)) {
                val obj = JSONObject()
                val artUrl = (tile["artworkUrl"] as? String) ?: ""
                obj.put("id", (tile["id"] as? String) ?: "")
                obj.put("title", (tile["title"] as? String) ?: "")
                obj.put("artworkUrl", artUrl)
                obj.put("kind", (tile["kind"] as? String) ?: "")
                obj.put("itemId", (tile["itemId"] as? String) ?: "")
                val previewArr = JSONArray()
                val rawPreviews = tile["previewArtworkUrls"] as? List<*>
                if (rawPreviews != null) {
                    for (u in rawPreviews.take(4)) {
                        val s = u as? String ?: continue
                        if (s.isNotEmpty()) {
                            previewArr.put(s)
                            if (!cachedTileArt.containsKey(s)) {
                                val disk = loadTileFromDisk(context, s)
                                if (disk != null) {
                                    cachedTileArt[s] = disk
                                } else {
                                    urlsToFetch.add(s)
                                }
                            }
                        }
                    }
                }
                obj.put("previewArtworkUrls", previewArr)
                arr.put(obj)
                if (artUrl.isNotEmpty() && !cachedTileArt.containsKey(artUrl)) {
                    val disk = loadTileFromDisk(context, artUrl)
                    if (disk != null) {
                        cachedTileArt[artUrl] = disk
                    } else {
                        urlsToFetch.add(artUrl)
                    }
                }
            }
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString("tilesJson", arr.toString()).apply()
            refreshAll(context)

            for (url in urlsToFetch.distinct()) {
                fetchTileBitmap(context, url)
            }
        }

        private fun parseValidTiles(tilesJson: String): List<JSONObject> {
            val parsedTiles = try {
                JSONArray(tilesJson)
            } catch (_: Exception) {
                JSONArray()
            }
            val validTiles = mutableListOf<JSONObject>()
            for (i in 0 until parsedTiles.length()) {
                val obj = parsedTiles.optJSONObject(i) ?: continue
                val artUrl = obj.optString("artworkUrl")
                if (artUrl.isNotEmpty() && !failedTileUrls.contains(artUrl)) {
                    validTiles.add(obj)
                }
            }
            return validTiles
        }

        private fun refreshAll(context: Context, preParsedTiles: List<JSONObject>? = null) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, JanthinaWidgetProvider::class.java)
            )
            if (ids.isEmpty()) return
            val validTiles = preParsedTiles ?: run {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val tilesJson = prefs.getString("tilesJson", "[]") ?: "[]"
                parseValidTiles(tilesJson)
            }
            for (id in ids) {
                updateAppWidget(context, manager, id, validTiles)
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
            preParsedTiles: List<JSONObject>? = null
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString("title", "Janthina") ?: "Janthina"
            val artist = prefs.getString("artist", "Tap to play music") ?: ""
            val isPlaying = prefs.getBoolean("isPlaying", false)
            val isFavorite = prefs.getBoolean("isFavorite", false)
            val isLongForm = prefs.getBoolean("isLongForm", false)
            val validTiles = preParsedTiles ?: parseValidTiles(
                prefs.getString("tilesJson", "[]") ?: "[]"
            )

            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val isLandscape = context.resources.configuration.orientation ==
                Configuration.ORIENTATION_LANDSCAPE
            var actualWidth = options.getInt(
                if (isLandscape) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
                else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH,
                280
            )
            var actualHeight = options.getInt(
                if (isLandscape) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT,
                140
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                val sizes = options.getParcelableArrayList<android.util.SizeF>(
                    AppWidgetManager.OPTION_APPWIDGET_SIZES
                )
                if (!sizes.isNullOrEmpty()) {
                    val chosen = if (isLandscape) {
                        sizes.maxByOrNull { it.width }
                    } else {
                        sizes.minByOrNull { it.width }
                    }
                    if (chosen != null && chosen.width > 0f && chosen.height > 0f) {
                        actualWidth = chosen.width.toInt()
                        actualHeight = chosen.height.toInt()
                    }
                }
            }

            // Match YouTube Music responsive breakpoints; ensure narrower
            // 2.5-row / 5-column grids cleanly show 5 tiles instead of 6.
            val cols: Int
            val showMeta: Boolean
            val showSecondaryBtn: Boolean
            val showCompactSpacer: Boolean
            when {
                actualWidth < 190 -> {
                    cols = 2
                    showMeta = false
                    showSecondaryBtn = false
                    showCompactSpacer = true
                }
                actualWidth < 275 -> {
                    cols = 3
                    showMeta = true
                    showSecondaryBtn = false
                    showCompactSpacer = false
                }
                else -> {
                    cols = ((actualWidth - 20) / 76).coerceIn(4, MAX_COLS)
                    showMeta = true
                    showSecondaryBtn = true
                    showCompactSpacer = false
                }
            }
            val rows = when {
                actualHeight >= 345 -> 3
                actualHeight >= 250 -> 2
                else -> 1
            }

            val views = RemoteViews(context.packageName, R.layout.janthina_widget)
            views.setViewVisibility(R.id.widget_meta_container, if (showMeta) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_compact_spacer, if (showCompactSpacer) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_btn_favorite, if (showSecondaryBtn) View.VISIBLE else View.GONE)

            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_artist, artist)
            views.setImageViewResource(
                R.id.widget_btn_play_pause,
                if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
            )
            views.setImageViewResource(
                R.id.widget_btn_favorite,
                when {
                    isLongForm -> R.drawable.ic_widget_replay_10
                    isFavorite -> R.drawable.ic_widget_fav_filled
                    else -> R.drawable.ic_widget_fav_outline
                }
            )

            val hsv = FloatArray(3)
            Color.colorToHSV(cachedAccentColor, hsv)
            val darkIcon = Color.HSVToColor(floatArrayOf(hsv[0], (hsv[1] * 0.70f).coerceIn(0.25f, 0.65f), 0.18f))
            val tilePlaceholder = Color.HSVToColor(floatArrayOf(hsv[0], (hsv[1] * 0.55f).coerceIn(0.12f, 0.45f), 0.24f))

            // Dynamic Material You tinting derived from current album art (API 31+)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val topBg = Color.HSVToColor(floatArrayOf(hsv[0], (hsv[1] * 0.65f).coerceIn(0.15f, 0.55f), 0.23f))
                val bottomBg = Color.HSVToColor(floatArrayOf(hsv[0], (hsv[1] * 0.45f).coerceIn(0.10f, 0.40f), 0.42f))
                val playBg = Color.HSVToColor(floatArrayOf(hsv[0], (hsv[1] * 0.45f).coerceIn(0.18f, 0.45f), 0.94f))
                val favBg = Color.HSVToColor(floatArrayOf(10f, 0.18f, 0.95f))

                views.setColorStateList(R.id.widget_top_pill, "setBackgroundTintList", ColorStateList.valueOf(topBg))
                views.setColorStateList(R.id.widget_bottom_pill, "setBackgroundTintList", ColorStateList.valueOf(bottomBg))
                views.setColorStateList(R.id.widget_btn_play_pause, "setBackgroundTintList", ColorStateList.valueOf(playBg))
                views.setColorStateList(R.id.widget_btn_favorite, "setBackgroundTintList", ColorStateList.valueOf(favBg))
            }
            views.setInt(R.id.widget_btn_play_pause, "setColorFilter", darkIcon)
            views.setInt(
                R.id.widget_btn_favorite,
                "setColorFilter",
                if (!isLongForm && isFavorite) Color.parseColor("#B3261E") else darkIcon
            )

            val artBitmap = cachedArt
            if (artBitmap != null) {
                views.setImageViewBitmap(R.id.widget_art, artBitmap)
            } else {
                views.setImageViewResource(R.id.widget_art, R.mipmap.ic_launcher_foreground)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            val openPending = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, openPending)
            views.setOnClickPendingIntent(R.id.widget_top_pill, openPending)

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

            val secondaryIntent = Intent(context, JanthinaWidgetProvider::class.java).apply {
                action = if (isLongForm) ACTION_REWIND_10 else ACTION_FAVORITE
            }
            val secondaryPending = PendingIntent.getBroadcast(
                context,
                if (isLongForm) 3 else 2,
                secondaryIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_btn_favorite, secondaryPending)

            for (r in 0 until MAX_ROWS) {
                views.setViewVisibility(ROW_IDS[r], if (r < rows) View.VISIBLE else View.GONE)
                for (c in 0 until MAX_COLS) {
                    val viewId = TILE_GRID[r][c]
                    if (r >= rows || c >= cols) {
                        views.setViewVisibility(viewId, View.GONE)
                        continue
                    }
                    views.setViewVisibility(viewId, View.VISIBLE)
                    val tileIdx = r * cols + c
                    if (tileIdx < validTiles.size) {
                        val obj = validTiles[tileIdx]
                        val artUrl = obj.optString("artworkUrl")
                        val kind = obj.optString("kind")
                        val itemId = obj.optString("itemId")
                        val tileTitle = obj.optString("title")
                        var bmp = cachedTileArt[artUrl] ?: loadTileFromDisk(context, artUrl)?.also {
                            cachedTileArt[artUrl] = it
                        }
                        if (kind == "mix") {
                            val previewArr = obj.optJSONArray("previewArtworkUrls")
                            val previewBmps = mutableListOf<Bitmap>()
                            if (previewArr != null) {
                                for (pi in 0 until minOf(previewArr.length(), 4)) {
                                    val purl = previewArr.optString(pi)
                                    if (purl.isEmpty()) continue
                                    val pb = cachedTileArt[purl] ?: loadTileFromDisk(context, purl)?.also {
                                        cachedTileArt[purl] = it
                                    }
                                    if (pb != null) {
                                        previewBmps.add(pb)
                                    } else {
                                        fetchTileBitmap(context, purl)
                                    }
                                }
                            }
                            if (bmp == null && previewBmps.isNotEmpty()) {
                                bmp = previewBmps.first()
                            }
                            if (bmp != null || previewBmps.isNotEmpty()) {
                                val mixKey = "$itemId:${tileTitle}:${previewBmps.size}:${bmp?.hashCode() ?: 0}"
                                bmp = cachedMixArt[mixKey] ?: composeMixBitmap(
                                    primary = bmp,
                                    previews = previewBmps,
                                    title = tileTitle,
                                ).also { cachedMixArt[mixKey] = it }
                            }
                        }
                        if (bmp != null) {
                            views.setInt(viewId, "setBackgroundResource", 0)
                            views.setImageViewBitmap(viewId, bmp)
                        } else {
                            views.setImageViewBitmap(viewId, null)
                            views.setInt(viewId, "setBackgroundResource", R.drawable.widget_tile_placeholder)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                views.setColorStateList(viewId, "setBackgroundTintList", ColorStateList.valueOf(tilePlaceholder))
                            }
                            fetchTileBitmap(context, artUrl)
                        }
                        val tileIntent = Intent(context, JanthinaWidgetProvider::class.java).apply {
                            action = ACTION_PLAY_TILE
                            putExtra("tile_index", tileIdx)
                            putExtra("tile_kind", kind)
                            putExtra("tile_item_id", itemId)
                            putExtra("tile_title", tileTitle)
                        }
                        val tilePending = PendingIntent.getBroadcast(
                            context,
                            10 + r * MAX_COLS + c,
                            tileIntent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                        views.setOnClickPendingIntent(viewId, tilePending)
                    } else {
                        views.setImageViewBitmap(viewId, null)
                        views.setInt(viewId, "setBackgroundResource", R.drawable.widget_tile_placeholder)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            views.setColorStateList(viewId, "setBackgroundTintList", ColorStateList.valueOf(tilePlaceholder))
                        }
                        views.setOnClickPendingIntent(viewId, openPending)
                    }
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun extractDominantColor(source: Bitmap): Int {
            val scaled = Bitmap.createScaledBitmap(source, 16, 16, true)
            try {
                var rSum = 0L
                var gSum = 0L
                var bSum = 0L
                var count = 0L
                for (x in 0 until scaled.width) {
                    for (y in 0 until scaled.height) {
                        val c = scaled.getPixel(x, y)
                        val r = Color.red(c)
                        val g = Color.green(c)
                        val b = Color.blue(c)
                        val luma = (0.299 * r + 0.587 * g + 0.114 * b)
                        if (luma > 25 && luma < 235) {
                            rSum += r
                            gSum += g
                            bSum += b
                            count++
                        }
                    }
                }
                if (count == 0L) return Color.parseColor("#6B5335")
                return Color.rgb((rSum / count).toInt(), (gSum / count).toInt(), (bSum / count).toInt())
            } finally {
                if (scaled !== source && !scaled.isRecycled) {
                    scaled.recycle()
                }
            }
        }

        private fun composeMixBitmap(
            primary: Bitmap?,
            previews: List<Bitmap>,
            title: String,
            size: Int = 180,
            radiusPx: Float = 32f,
        ): Bitmap {
            val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(out)
            val clipPath = Path().apply {
                addRoundRect(RectF(0f, 0f, size.toFloat(), size.toFloat()), radiusPx, radiusPx, Path.Direction.CW)
            }
            canvas.save()
            canvas.clipPath(clipPath)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            if (previews.size >= 4) {
                val half = size / 2
                val cells = arrayOf(
                    Rect(0, 0, half, half),
                    Rect(half, 0, size, half),
                    Rect(0, half, half, size),
                    Rect(half, half, size, size),
                )
                for (i in 0 until 4) {
                    val b = previews[i]
                    canvas.drawBitmap(b, Rect(0, 0, b.width, b.height), cells[i], paint)
                }
            } else if (primary != null) {
                canvas.drawBitmap(primary, Rect(0, 0, primary.width, primary.height), Rect(0, 0, size, size), paint)
            }
            // Subtle bottom gradient scrim for legible mix label
            val scrimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(
                    0f,
                    size * 0.42f,
                    0f,
                    size.toFloat(),
                    Color.TRANSPARENT,
                    Color.argb(215, 12, 12, 18),
                    Shader.TileMode.CLAMP,
                )
            }
            canvas.drawRect(0f, size * 0.42f, size.toFloat(), size.toFloat(), scrimPaint)

            if (title.isNotEmpty()) {
                val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.WHITE
                    textSize = 24f
                    typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    setShadowLayer(4f, 0f, 1.5f, Color.argb(180, 0, 0, 0))
                }
                val maxW = size - 20f
                val display = if (textPaint.measureText(title) > maxW) {
                    var cut = title
                    while (cut.length > 1 && textPaint.measureText("$cut…") > maxW) {
                        cut = cut.dropLast(1)
                    }
                    "${cut.trimEnd()}…"
                } else {
                    title
                }
                canvas.drawText(display, 10f, size - 14f, textPaint)
            }
            canvas.restore()
            return out
        }

        private fun roundBitmap(source: Bitmap, radiusPx: Float, targetSize: Int): Bitmap {
            val minDim = minOf(source.width, source.height)
            val cropX = (source.width - minDim) / 2
            val cropY = (source.height - minDim) / 2
            val square = Bitmap.createBitmap(source, cropX, cropY, minDim, minDim)
            val size = minDim.coerceAtMost(targetSize)
            val scaled = Bitmap.createScaledBitmap(square, size, size, true)
            try {
                val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(out)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG)
                val rect = Rect(0, 0, size, size)
                canvas.drawRoundRect(RectF(rect), radiusPx, radiusPx, paint)
                paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
                canvas.drawBitmap(scaled, rect, rect, paint)
                return out
            } finally {
                if (scaled !== square && scaled !== source && !scaled.isRecycled) {
                    scaled.recycle()
                }
                if (square !== source && !square.isRecycled) {
                    square.recycle()
                }
            }
        }
    }
}
