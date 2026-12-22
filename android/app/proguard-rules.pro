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

# ML Kit GenAI / Android AICore
-keep class com.google.mlkit.genai.** { *; }
-keep class com.google.android.apps.aicore.** { *; }
-keep class com.google.android.aicore.** { *; }
