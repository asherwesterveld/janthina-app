package app.janthina.player

import android.content.Context
import android.os.ParcelFileDescriptor
import android.util.Log
import com.google.mlkit.genai.common.DownloadStatus
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.common.audio.AudioSource
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.speechrecognition.SpeechRecognition
import com.google.mlkit.genai.speechrecognition.SpeechRecognizer
import com.google.mlkit.genai.speechrecognition.SpeechRecognizerOptions
import com.google.mlkit.genai.speechrecognition.SpeechRecognizerResponse
import com.google.mlkit.genai.speechrecognition.speechRecognizerOptions
import com.google.mlkit.genai.speechrecognition.speechRecognizerRequest
import kotlinx.coroutines.withTimeoutOrNull
import java.io.File
import java.util.Locale

internal object AdSkipAiDelegate {
    private var cachedRecognizer: SpeechRecognizer? = null
    private var cachedRecognizerMode: String? = null

    suspend fun checkAiCoreStatus(): String = try {
        val client = Generation.getClient()
        when (val status = client.checkStatus()) {
            FeatureStatus.AVAILABLE -> "available"
            FeatureStatus.DOWNLOADABLE -> "downloadable"
            FeatureStatus.DOWNLOADING -> "downloading"
            FeatureStatus.UNAVAILABLE -> {
                Log.w("AdSkipBridge", "AICore checkStatus returned UNAVAILABLE")
                "unavailable"
            }
            else -> {
                Log.w("AdSkipBridge", "AICore checkStatus returned unknown code: $status")
                "unavailable"
            }
        }
    } catch (e: Throwable) {
        Log.w("AdSkipBridge", "AICore checkStatus failed", e)
        val top = e.stackTrace.firstOrNull()?.let {
            "${it.className}.${it.methodName}:${it.lineNumber}"
        } ?: ""
        "error:${e.javaClass.simpleName}:${e.message ?: ""} @ $top"
    }

    suspend fun testGeminiNano(): String {
        val startMs = System.currentTimeMillis()
        return try {
            val client = Generation.getClient()
            val response = client.generateContent("Reply with the single word READY.")
            val text = response.candidates.firstOrNull()?.text?.trim() ?: "(empty)"
            val elapsed = System.currentTimeMillis() - startMs
            "ok:${elapsed}ms:$text"
        } catch (e: Throwable) {
            Log.w("AdSkipBridge", "Gemini Nano test failed", e)
            "error:${e.javaClass.simpleName}:${e.message ?: ""}"
        }
    }

    suspend fun downloadAiCoreModel(): Boolean = try {
        val client = Generation.getClient()
        var completed = false
        client.download().collect { status ->
            if (status is DownloadStatus.DownloadCompleted) {
                completed = true
            }
        }
        completed
    } catch (_: Throwable) {
        false
    }

    suspend fun analyzeTranscriptWithGeminiNano(prompt: String): String = try {
        val client = Generation.getClient()
        val response = client.generateContent(prompt)
        response.candidates.firstOrNull()?.text ?: ""
    } catch (e: Throwable) {
        Log.w("AdSkipBridge", "Gemini Nano generateContent failed", e)
        ""
    }

    suspend fun checkSpeechStatus(context: Context?): Map<String, Any?> {
        return try {
            val basicOpts = speechRecognizerOptions {
                locale = Locale.US
                preferredMode = SpeechRecognizerOptions.Mode.MODE_BASIC
            }
            val basicClient = SpeechRecognition.getClient(basicOpts)
            val basicStatus = try {
                basicClient.checkStatus()
            } finally {
                try { basicClient.close() } catch (_: Throwable) {}
            }
            if (basicStatus != FeatureStatus.UNAVAILABLE) {
                return hashMapOf(
                    "available" to (basicStatus == FeatureStatus.AVAILABLE),
                    "status" to statusName(basicStatus),
                    "mode" to "basic",
                )
            }
            val advOpts = speechRecognizerOptions {
                locale = Locale.US
                preferredMode = SpeechRecognizerOptions.Mode.MODE_ADVANCED
            }
            val advClient = SpeechRecognition.getClient(advOpts)
            val advStatus = try {
                advClient.checkStatus()
            } finally {
                try { advClient.close() } catch (_: Throwable) {}
            }
            hashMapOf(
                "available" to (advStatus == FeatureStatus.AVAILABLE),
                "status" to statusName(advStatus),
                "mode" to "advanced",
            )
        } catch (e: Throwable) {
            Log.w("AdSkipBridge", "checkSpeechStatus failed", e)
            hashMapOf(
                "available" to false,
                "status" to "error:${e.javaClass.simpleName}:${e.message ?: ""}",
                "mode" to "none",
            )
        }
    }

    private fun statusName(code: Int): String = when (code) {
        FeatureStatus.AVAILABLE -> "available"
        FeatureStatus.DOWNLOADABLE -> "downloadable"
        FeatureStatus.DOWNLOADING -> "downloading"
        FeatureStatus.UNAVAILABLE -> "unavailable"
        else -> "unknown:$code"
    }

    fun closeCachedSpeechRecognizer() {
        val existing = cachedRecognizer
        cachedRecognizer = null
        cachedRecognizerMode = null
        if (existing != null) {
            try { existing.close() } catch (_: Throwable) {}
        }
    }

    private suspend fun getOrCreateSpeechRecognizer(): Pair<SpeechRecognizer, String>? {
        val existing = cachedRecognizer
        val existingMode = cachedRecognizerMode
        if (existing != null && existingMode != null) {
            return existing to existingMode
        }
        val modes = listOf(
            "basic" to SpeechRecognizerOptions.Mode.MODE_BASIC,
            "advanced" to SpeechRecognizerOptions.Mode.MODE_ADVANCED,
        )
        for ((modeLabel, mode) in modes) {
            val options = speechRecognizerOptions {
                locale = Locale.US
                preferredMode = mode
            }
            val recognizer = SpeechRecognition.getClient(options)
            try {
                var status = recognizer.checkStatus()
                if (status == FeatureStatus.UNAVAILABLE) {
                    try { recognizer.close() } catch (_: Throwable) {}
                    continue
                }
                if (status == FeatureStatus.DOWNLOADABLE) {
                    recognizer.download().collect { dl ->
                        if (dl is DownloadStatus.DownloadCompleted) {
                            status = FeatureStatus.AVAILABLE
                        }
                    }
                }
                if (status == FeatureStatus.AVAILABLE || status == FeatureStatus.DOWNLOADING) {
                    cachedRecognizer = recognizer
                    cachedRecognizerMode = modeLabel
                    return recognizer to modeLabel
                }
                try { recognizer.close() } catch (_: Throwable) {}
            } catch (e: Throwable) {
                Log.w("AdSkipBridge", "getOrCreateSpeechRecognizer ($modeLabel) failed", e)
                try { recognizer.close() } catch (_: Throwable) {}
            }
        }
        return null
    }

    suspend fun transcribePcmWithMlKit(
        pcmFile: File,
        durationMs: Int,
    ): Pair<Map<String, Any?>?, String?> {
        var lastErr: String? = null
        for (attempt in 0..1) {
            val pair = getOrCreateSpeechRecognizer() ?: break
            val (recognizer, modeLabel) = pair
            var pfd: ParcelFileDescriptor? = null
            try {
                pfd = ParcelFileDescriptor.open(pcmFile, ParcelFileDescriptor.MODE_READ_ONLY)
                val request = speechRecognizerRequest {
                    audioSource = AudioSource.fromPfd(pfd, AudioSource.Mode.ONE_SHOT)
                }
                val finals = mutableListOf<String>()
                var lastPartial = ""
                var errorMsg: String? = null
                val timeoutMs = (durationMs.toLong() + 15_000L).coerceIn(25_000L, 60_000L)
                Log.i(
                    "AdSkipBridge",
                    "STT start mode=$modeLabel bytes=${pcmFile.length()} timeout=${timeoutMs}ms attempt=${attempt + 1}",
                )
                withTimeoutOrNull(timeoutMs) {
                    recognizer.startRecognition(request).collect { response ->
                        when (response) {
                            is SpeechRecognizerResponse.FinalTextResponse -> {
                                val t = response.text.trim()
                                if (t.isNotEmpty()) {
                                    finals.add(t)
                                    lastPartial = ""
                                }
                            }
                            is SpeechRecognizerResponse.PartialTextResponse -> {
                                val t = response.text.trim()
                                if (t.isNotEmpty()) lastPartial = t
                            }
                            is SpeechRecognizerResponse.ErrorResponse -> {
                                errorMsg = response.e.message ?: response.e.javaClass.simpleName
                                Log.w("AdSkipBridge", "STT ErrorResponse ($modeLabel): $errorMsg")
                            }
                            else -> {}
                        }
                    }
                }
                if (lastPartial.isNotEmpty() && (finals.isEmpty() || finals.last() != lastPartial)) {
                    finals.add(lastPartial)
                }
                val text = finals.joinToString(" ")
                val preview = text.take(60)
                Log.i(
                    "AdSkipBridge",
                    "STT done mode=$modeLabel len=${text.length} err=$errorMsg text=\"$preview\"",
                )
                if (errorMsg != null && (attempt == 0 || text.isEmpty())) {
                    lastErr = errorMsg
                    closeCachedSpeechRecognizer()
                    continue
                }
                return hashMapOf<String, Any?>(
                    "ok" to true,
                    "text" to text,
                    "utterances" to finals.toList(),
                    "mode" to modeLabel,
                    "bytes" to pcmFile.length(),
                    "error" to errorMsg,
                ) to null
            } catch (e: Throwable) {
                Log.w("AdSkipBridge", "transcribePcmFile ($modeLabel) failed", e)
                lastErr = "${e.javaClass.simpleName}:${e.message ?: ""}"
                closeCachedSpeechRecognizer()
            } finally {
                try { pfd?.close() } catch (_: Throwable) {}
            }
        }
        return null to lastErr
    }
}
