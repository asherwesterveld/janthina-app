package com.ryanheise.audioservice

import android.media.AudioManager
import android.support.v4.media.session.MediaSessionCompat
import androidx.media.VolumeProviderCompat
import androidx.mediarouter.media.MediaRouter

object AudioServiceRebinder {
    fun rebindListener() {
        try {
            val handler = AudioServicePlugin.audioHandlerInterface()
            AudioService.init(handler)
        } catch (_: Throwable) {
        }
    }

    fun getMediaSession(): MediaSessionCompat? {
        return try {
            val svc = AudioService.instance ?: return null
            val field = AudioService::class.java.getDeclaredField("mediaSession")
            field.isAccessible = true
            field.get(svc) as? MediaSessionCompat
        } catch (_: Throwable) {
            null
        }
    }

    fun attachMediaRouter(router: MediaRouter?) {
        if (router == null) return
        try {
            val ms = getMediaSession() ?: return
            router.setMediaSessionCompat(ms)
        } catch (_: Throwable) {
        }
    }

    fun setRemoteVolumeProvider(provider: VolumeProviderCompat) {
        try {
            getMediaSession()?.setPlaybackToRemote(provider)
        } catch (_: Throwable) {
        }
    }

    fun setLocalPlayback() {
        try {
            getMediaSession()?.setPlaybackToLocal(AudioManager.STREAM_MUSIC)
        } catch (_: Throwable) {
        }
    }
}
