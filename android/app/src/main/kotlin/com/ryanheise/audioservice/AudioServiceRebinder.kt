package com.ryanheise.audioservice

import android.support.v4.media.session.MediaSessionCompat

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
}
