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

# ML Kit GenAI / Common / Android AICore (AGP 9 R8 full mode)
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.apps.aicore.** { *; }
-keep class com.google.android.aicore.** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
-keep class com.google.android.gms.internal.mlkit_** { *; }
-keep class com.google.android.gms.internal.aicore.** { *; }
