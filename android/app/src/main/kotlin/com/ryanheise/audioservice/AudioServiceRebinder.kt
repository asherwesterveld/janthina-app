package com.ryanheise.audioservice

import android.content.Context
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat

object AudioServiceRebinder {
    fun rebindListener() {
        try {
            val handler = AudioServicePlugin.audioHandlerInterface()
            AudioService.init(handler)
        } catch (_: Throwable) {
        }
    }

    fun dismissLocalNotification(context: Context) {
        try {
            val svc = AudioService.instance
            if (svc != null) {
                svc.stop()
                ServiceCompat.stopForeground(svc, ServiceCompat.STOP_FOREGROUND_REMOVE)
            }
            NotificationManagerCompat.from(context).cancel(1124)
        } catch (_: Throwable) {
        }
    }
}
