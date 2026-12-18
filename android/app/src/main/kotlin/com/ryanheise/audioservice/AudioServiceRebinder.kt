package com.ryanheise.audioservice

import android.support.v4.media.session.MediaSessionCompat
import androidx.mediarouter.media.MediaRouter

object AudioServiceRebinder {
    private var boundSessionToken: MediaSessionCompat.Token? = null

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
            val token = ms.sessionToken
            if (token == boundSessionToken) return
            boundSessionToken = token
            router.setMediaSessionCompat(ms)
        } catch (_: Throwable) {
        }
    }
}
