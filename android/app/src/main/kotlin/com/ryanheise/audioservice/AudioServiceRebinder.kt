package com.ryanheise.audioservice

object AudioServiceRebinder {
    fun rebindListener() {
        try {
            val handler = AudioServicePlugin.audioHandlerInterface()
            AudioService.init(handler)
        } catch (_: Throwable) {
        }
    }
}
