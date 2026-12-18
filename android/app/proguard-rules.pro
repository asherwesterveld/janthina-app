# Janthina app classes (CastOptionsProvider, CastBridge, JanthinaWidgetProvider, MainActivity)
-keep class app.janthina.player.** { *; }

# Google Cast SDK & MediaRouter
-keep class com.google.android.gms.cast.** { *; }
-keep class androidx.mediarouter.** { *; }

# Audio Service & Just Audio
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.just_audio.** { *; }

# Background Downloader
-keep class com.bbflight.background_downloader.** { *; }
