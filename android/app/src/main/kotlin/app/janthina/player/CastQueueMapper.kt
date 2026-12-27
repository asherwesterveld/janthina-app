package app.janthina.player

import android.net.Uri
import androidx.mediarouter.media.MediaRouteSelector
import androidx.mediarouter.media.MediaRouter
import com.google.android.gms.cast.MediaInfo
import com.google.android.gms.cast.MediaMetadata
import com.google.android.gms.cast.MediaStatus
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import com.google.android.gms.common.images.WebImage
import org.json.JSONObject

internal object CastQueueMapper {
    fun serializeMediaInfo(info: MediaInfo): HashMap<String, Any?> {
        val meta = info.metadata
        val custom = info.customData
        val artUrl = meta?.images?.firstOrNull()?.url?.toString()
        return hashMapOf(
            "contentId" to info.contentId,
            "title" to (meta?.getString(MediaMetadata.KEY_TITLE) ?: "Casting"),
            "artist" to (meta?.getString(MediaMetadata.KEY_ARTIST)
                ?: meta?.getString(MediaMetadata.KEY_SUBTITLE) ?: ""),
            "album" to meta?.getString(MediaMetadata.KEY_ALBUM_TITLE),
            "artworkUrl" to artUrl,
            "durationMs" to info.streamDuration,
            "trackId" to custom?.optString("trackId", "")?.takeIf { it.isNotEmpty() },
            "albumId" to custom?.optString("albumId", "")?.takeIf { it.isNotEmpty() },
            "artistId" to custom?.optString("artistId", "")?.takeIf { it.isNotEmpty() },
            "kind" to custom?.optString("kind", "")?.takeIf { it.isNotEmpty() }
        )
    }

    fun buildMediaInfo(trackMap: Map<*, *>): MediaInfo {
        val url = (trackMap["url"] as? String) ?: ""
        val title = (trackMap["title"] as? String) ?: "Track"
        val artist = (trackMap["artist"] as? String) ?: ""
        val album = trackMap["album"] as? String
        val artworkUrl = trackMap["artworkUrl"] as? String
        val trackId = trackMap["trackId"] as? String
        val albumId = trackMap["albumId"] as? String
        val artistId = trackMap["artistId"] as? String
        val kind = trackMap["kind"] as? String
        val durationMs = (trackMap["durationMs"] as? Number)?.toLong() ?: -1L

        val meta = MediaMetadata(MediaMetadata.MEDIA_TYPE_MUSIC_TRACK).apply {
            putString(MediaMetadata.KEY_TITLE, title)
            putString(MediaMetadata.KEY_ARTIST, artist)
            if (!album.isNullOrEmpty()) {
                putString(MediaMetadata.KEY_ALBUM_TITLE, album)
            }
            parseHttpArtworkUri(artworkUrl)?.let { artUri ->
                addImage(WebImage(artUri))
            }
        }
        val custom = JSONObject().apply {
            if (!trackId.isNullOrEmpty()) put("trackId", trackId)
            if (!albumId.isNullOrEmpty()) put("albumId", albumId)
            if (!artistId.isNullOrEmpty()) put("artistId", artistId)
            if (!kind.isNullOrEmpty()) put("kind", kind)
        }
        val contentType = resolveAudioMimeType(url)
        val builder = MediaInfo.Builder(url)
            .setStreamType(MediaInfo.STREAM_TYPE_BUFFERED)
            .setMetadata(meta)
            .setCustomData(custom)
        if (contentType != null) {
            builder.setContentType(contentType)
        }
        if (durationMs > 0L) {
            builder.setStreamDuration(durationMs)
        }
        return builder.build()
    }

    fun serializeRoutes(
        router: MediaRouter?,
        selector: MediaRouteSelector?,
    ): List<Map<String, Any?>> {
        if (router == null || selector == null) return emptyList()
        return router.routes
            .filter { !it.isDefault && it.isEnabled && it.matchesSelector(selector) }
            .map { route ->
                hashMapOf<String, Any?>(
                    "id" to route.id,
                    "name" to route.name,
                    "model" to (route.description ?: ""),
                    "isSelected" to route.isSelected
                )
            }
    }

    fun buildSessionStateMap(
        session: CastSession?,
        attachedClient: RemoteMediaClient?,
        overridePosMs: Long? = null,
        overrideDurMs: Long? = null,
    ): Map<String, Any?> {
        val connected = session != null && (session.isConnected || session.isConnecting)
        if (!connected) {
            return hashMapOf(
                "supported" to true,
                "connected" to false,
                "isPlaying" to false,
                "isBuffering" to false,
                "positionMs" to 0L,
                "durationMs" to 0L,
                "volume" to 0.6
            )
        }
        val device = session!!.castDevice
        val client = attachedClient ?: session.remoteMediaClient
        val status = client?.mediaStatus
        val pState = status?.playerState ?: MediaStatus.PLAYER_STATE_UNKNOWN
        val posMs = overridePosMs ?: (client?.approximateStreamPosition ?: 0L)
        val durMs = overrideDurMs ?: (status?.mediaInfo?.streamDuration ?: 0L)
        val currentTrackId = status?.mediaInfo?.customData?.optString("trackId", "")?.takeIf { it.isNotEmpty() }
        val vol = try {
            session.volume.coerceIn(0.0, 1.0)
        } catch (_: Throwable) {
            0.6
        }
        return hashMapOf(
            "supported" to true,
            "connected" to true,
            "deviceId" to (device?.deviceId ?: ""),
            "deviceName" to (device?.friendlyName ?: "Cast Device"),
            "deviceModel" to (device?.modelName ?: ""),
            "volume" to vol,
            "isPlaying" to (pState == MediaStatus.PLAYER_STATE_PLAYING),
            "isBuffering" to (pState == MediaStatus.PLAYER_STATE_BUFFERING),
            "positionMs" to posMs.coerceAtLeast(0L),
            "durationMs" to durMs.coerceAtLeast(0L),
            "currentTrackId" to currentTrackId
        )
    }

    private fun parseHttpArtworkUri(artworkUrl: String?): Uri? {
        if (artworkUrl.isNullOrBlank()) return null
        return try {
            val uri = Uri.parse(artworkUrl)
            val scheme = uri.scheme?.lowercase()
            if ((scheme == "http" || scheme == "https") && !uri.host.isNullOrBlank()) {
                uri
            } else {
                null
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun resolveAudioMimeType(url: String): String? {
        if (url.isEmpty()) return null
        val path = try {
            Uri.parse(url).path?.lowercase()
        } catch (_: Throwable) {
            null
        } ?: url.substringBefore('?').substringBefore('#').lowercase()
        return when {
            path.endsWith(".mp3") -> "audio/mpeg"
            path.endsWith(".m4a") || path.endsWith(".m4b") || path.endsWith(".mp4") -> "audio/mp4"
            path.endsWith(".ogg") || path.endsWith(".opus") -> "audio/ogg"
            path.endsWith(".flac") -> "audio/flac"
            else -> null
        }
    }
}
