package app.janthina.player

import android.content.Context
import android.os.Build
import android.speech.SpeechRecognizer as PlatformSpeechRecognizer
import java.io.File

internal object AdSkipAiDelegate {
    suspend fun checkAiCoreStatus(): String = "unavailable"

    suspend fun testGeminiNano(): String = "error:Unsupported:Not available in FOSS build"

    suspend fun downloadAiCoreModel(): Boolean = false

    suspend fun analyzeTranscriptWithGeminiNano(prompt: String): String = ""

    suspend fun checkSpeechStatus(context: Context?): Map<String, Any?> {
        if (context != null &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            PlatformSpeechRecognizer.isOnDeviceRecognitionAvailable(context)
        ) {
            return hashMapOf(
                "available" to true,
                "status" to "available",
                "mode" to "platform_on_device",
            )
        }
        return hashMapOf(
            "available" to false,
            "status" to "unavailable",
            "mode" to "none",
        )
    }

    fun closeCachedSpeechRecognizer() {}

    suspend fun transcribePcmWithMlKit(
        pcmFile: File,
        durationMs: Int,
    ): Pair<Map<String, Any?>?, String?> = null to null
}
