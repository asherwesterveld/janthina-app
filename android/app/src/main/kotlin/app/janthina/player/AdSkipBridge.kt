package app.janthina.player

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import com.google.mlkit.genai.common.DownloadStatus
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.prompt.Generation
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.sqrt

object AdSkipBridge {
    private const val CHANNEL_NAME = "app.janthina.player/ad_skip"
    private const val PREFS_PENDING = "janthina_ad_skip_pending"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val channels = mutableMapOf<Int, MethodChannel>()
    private var appContext: Context? = null

    fun attach(context: Context, engine: FlutterEngine) {
        appContext = context.applicationContext
        val key = System.identityHashCode(engine)
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler { call, result -> handleCall(call, result) }
        channels[key] = channel
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        val ctx = appContext
        when (call.method) {
            "checkAiCoreStatus" -> {
                scope.launch {
                    val statusStr = try {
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
                    mainHandler.post { result.success(statusStr) }
                }
            }

            "testGeminiNano" -> {
                scope.launch {
                    val startMs = System.currentTimeMillis()
                    val output = try {
                        val client = Generation.getClient()
                        val response = client.generateContent("Reply with the single word READY.")
                        val text = response.candidates.firstOrNull()?.text?.trim() ?: "(empty)"
                        val elapsed = System.currentTimeMillis() - startMs
                        "ok:${elapsed}ms:$text"
                    } catch (e: Throwable) {
                        Log.w("AdSkipBridge", "Gemini Nano test failed", e)
                        "error:${e.javaClass.simpleName}:${e.message ?: ""}"
                    }
                    mainHandler.post { result.success(output) }
                }
            }

            "downloadAiCoreModel" -> {
                scope.launch {
                    val ok = try {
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
                    mainHandler.post { result.success(ok) }
                }
            }

            "analyzeTranscriptWithGeminiNano" -> {
                val prompt = call.argument<String>("prompt") ?: ""
                if (prompt.isEmpty()) {
                    result.success("")
                    return
                }
                scope.launch {
                    val text = try {
                        val client = Generation.getClient()
                        val response = client.generateContent(prompt)
                        response.candidates.firstOrNull()?.text ?: ""
                    } catch (e: Throwable) {
                        Log.w("AdSkipBridge", "Gemini Nano generateContent failed", e)
                        ""
                    }
                    mainHandler.post { result.success(text) }
                }
            }

            "analyzeAudioFile" -> {
                val filePath = call.argument<String>("filePath") ?: ""
                scope.launch {
                    val payload = try {
                        analyzeAudioNative(filePath)
                    } catch (_: Throwable) {
                        null
                    }
                    mainHandler.post { result.success(payload) }
                }
            }

            "extractFingerprint" -> {
                val filePath = call.argument<String>("filePath") ?: ""
                val startMs = call.argument<Int>("startMs") ?: 0
                val endMs = call.argument<Int>("endMs") ?: 0
                scope.launch {
                    val sig = try {
                        extractFingerprintNative(filePath, startMs, endMs)
                    } catch (_: Throwable) {
                        emptyList<Double>()
                    }
                    mainHandler.post { result.success(sig) }
                }
            }

            "scheduleChargingAnalysis" -> {
                val episodeId = call.argument<String>("episodeId") ?: ""
                val feedUrl = call.argument<String>("feedUrl") ?: ""
                val filePath = call.argument<String>("filePath") ?: ""
                if (ctx == null || episodeId.isEmpty() || filePath.isEmpty()) {
                    result.success(false)
                    return
                }
                val constraints = Constraints.Builder()
                    .setRequiresCharging(true)
                    .setRequiresBatteryNotLow(true)
                    .build()
                val inputData = Data.Builder()
                    .putString("episodeId", episodeId)
                    .putString("feedUrl", feedUrl)
                    .putString("filePath", filePath)
                    .build()
                val work = OneTimeWorkRequestBuilder<AdAnalysisWorker>()
                    .setConstraints(constraints)
                    .setInputData(inputData)
                    .build()
                WorkManager.getInstance(ctx).enqueueUniqueWork(
                    "ad_skip_$episodeId",
                    ExistingWorkPolicy.KEEP,
                    work
                )
                result.success(true)
            }

            "consumePendingResults" -> {
                if (ctx == null) {
                    result.success(emptyList<Map<String, Any?>>())
                    return
                }
                val prefs = ctx.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                val raw = prefs.getString("results", "[]") ?: "[]"
                prefs.edit().remove("results").apply()
                val out = mutableListOf<Map<String, Any?>>()
                try {
                    val arr = JSONArray(raw)
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        out.add(
                            hashMapOf(
                                "episodeId" to obj.optString("episodeId"),
                                "feedUrl" to obj.optString("feedUrl"),
                                "filePath" to obj.optString("filePath"),
                                "analysisJson" to obj.optString("analysisJson")
                            )
                        )
                    }
                } catch (_: Throwable) {
                }
                result.success(out)
            }

            else -> result.notImplemented()
        }
    }

    internal fun savePendingResult(
        context: Context,
        episodeId: String,
        feedUrl: String,
        filePath: String,
        analysisJson: String
    ) {
        val prefs = context.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
        val arr = try {
            JSONArray(prefs.getString("results", "[]") ?: "[]")
        } catch (_: Throwable) {
            JSONArray()
        }
        arr.put(
            JSONObject()
                .put("episodeId", episodeId)
                .put("feedUrl", feedUrl)
                .put("filePath", filePath)
                .put("analysisJson", analysisJson)
        )
        prefs.edit().putString("results", arr.toString()).apply()
        mainHandler.post {
            channels.values.forEach { ch ->
                try {
                    ch.invokeMethod("onChargingAnalysisReady", episodeId)
                } catch (_: Throwable) {
                }
            }
        }
    }

    internal fun analyzeAudioNative(filePath: String): Map<String, Any?>? {
        val file = File(filePath)
        if (!file.exists() || !file.canRead()) return null

        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(filePath)
            var audioTrack = -1
            var format: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val f = extractor.getTrackFormat(i)
                val mime = f.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    audioTrack = i
                    format = f
                    break
                }
            }
            if (audioTrack < 0 || format == null) return null
            extractor.selectTrack(audioTrack)
            val durationUs = if (format.containsKey(MediaFormat.KEY_DURATION)) {
                format.getLong(MediaFormat.KEY_DURATION)
            } else {
                0L
            }
            val durationMs = (durationUs / 1000L).toInt().coerceAtLeast(0)
            val sampleRate = if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                44100
            }
            val channels = if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            } else {
                1
            }

            // Cap full decoding to 60 minutes (first 3600 1-sec frames) to protect memory/time.
            val maxSeconds = (durationMs / 1000).coerceIn(1, 3600)
            val rmsFrames = DoubleArray(maxSeconds)
            val zcrFrames = DoubleArray(maxSeconds)

            val mime = format.getString(MediaFormat.KEY_MIME)!!
            val codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false
            var sampleCursor = 0L
            val samplesPerSec = (sampleRate * channels).coerceAtLeast(1)
            val sumSq = DoubleArray(maxSeconds)
            val zcCount = IntArray(maxSeconds)
            val sampleCount = IntArray(maxSeconds)
            var prevSample = 0.0

            try {
                while (!outputDone) {
                    if (!inputDone) {
                        val inIdx = codec.dequeueInputBuffer(10_000L)
                        if (inIdx >= 0) {
                            val inBuf = codec.getInputBuffer(inIdx)
                            if (inBuf != null) {
                                val read = extractor.readSampleData(inBuf, 0)
                                if (read < 0) {
                                    codec.queueInputBuffer(
                                        inIdx, 0, 0, 0L,
                                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                    )
                                    inputDone = true
                                } else {
                                    codec.queueInputBuffer(inIdx, 0, read, extractor.sampleTime, 0)
                                    extractor.advance()
                                }
                            }
                        }
                    }

                    val outIdx = codec.dequeueOutputBuffer(bufferInfo, 10_000L)
                    if (outIdx >= 0) {
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            outputDone = true
                        }
                        val outBuf = codec.getOutputBuffer(outIdx)
                        if (outBuf != null && bufferInfo.size > 0) {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            val shortBuf = outBuf.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                            // Subsample every 4th sample for fast envelope analysis.
                            var i = 0
                            val n = shortBuf.remaining()
                            while (i < n) {
                                val sec = ((sampleCursor + i) / samplesPerSec).toInt()
                                if (sec >= maxSeconds) {
                                    outputDone = true
                                    break
                                }
                                val v = shortBuf.get(i) / 32768.0
                                sumSq[sec] += v * v
                                if ((v >= 0 && prevSample < 0) || (v < 0 && prevSample >= 0)) {
                                    zcCount[sec]++
                                }
                                prevSample = v
                                sampleCount[sec]++
                                i += 4 * channels
                            }
                            sampleCursor += n
                        }
                        codec.releaseOutputBuffer(outIdx, false)
                    }
                }
            } finally {
                codec.stop()
                codec.release()
            }

            for (s in 0 until maxSeconds) {
                val c = sampleCount[s]
                if (c > 0) {
                    rmsFrames[s] = sqrt(sumSq[s] / c)
                    zcrFrames[s] = zcCount[s].toDouble() / c
                }
            }

            val silenceBoundaries = mutableListOf<Int>()
            val musicBoundaries = mutableListOf<Int>()
            var inSilence = false
            for (s in 0 until maxSeconds) {
                if (rmsFrames[s] < 0.015) {
                    if (!inSilence) {
                        silenceBoundaries.add(s * 1000)
                        inSilence = true
                    }
                } else {
                    inSilence = false
                }
                if (s > 0 && abs(rmsFrames[s] - rmsFrames[s - 1]) > 0.09 &&
                    abs(zcrFrames[s] - zcrFrames[s - 1]) > 0.04
                ) {
                    musicBoundaries.add(s * 1000)
                }
            }

            // Build 32-bin normalized energy windows for fast fingerprint matching:
            // first 3 min, last 3 min, and 30s windows around detected boundaries.
            val candidateStarts = linkedSetOf<Int>()
            var t = 0
            while (t < minOf(180, maxSeconds)) {
                candidateStarts.add(t)
                t += 30
            }
            val tailStart = (maxSeconds - 180).coerceAtLeast(0)
            t = tailStart
            while (t < maxSeconds) {
                candidateStarts.add(t)
                t += 30
            }
            for (bMs in (silenceBoundaries + musicBoundaries).take(40)) {
                val bSec = (bMs / 1000).coerceIn(0, (maxSeconds - 1).coerceAtLeast(0))
                candidateStarts.add(bSec)
            }

            val windows = mutableListOf<Map<String, Any?>>()
            for (startSec in candidateStarts.take(60)) {
                val endSec = (startSec + 30).coerceAtMost(maxSeconds)
                if (endSec - startSec < 5) continue
                val sig = buildSignature(rmsFrames, startSec, endSec)
                windows.add(
                    hashMapOf(
                        "startMs" to startSec * 1000,
                        "endMs" to endSec * 1000,
                        "signature" to sig
                    )
                )
            }

            val buckets = (maxSeconds + 4) / 5
            val rmsPer5Sec = DoubleArray(buckets) { b ->
                val a = b * 5
                val z = minOf(maxSeconds, a + 5)
                var maxRms = 0.0
                for (s in a until z) {
                    if (rmsFrames[s] > maxRms) maxRms = rmsFrames[s]
                }
                maxRms
            }.toList()

            return hashMapOf(
                "durationMs" to durationMs,
                "silenceBoundariesMs" to silenceBoundaries.take(100),
                "musicBoundariesMs" to musicBoundaries.take(100),
                "rmsPer5Sec" to rmsPer5Sec,
                "windows" to windows
            )
        } finally {
            extractor.release()
        }
    }

    private fun extractFingerprintNative(
        filePath: String,
        startMs: Int,
        endMs: Int
    ): List<Double> {
        if (endMs <= startMs) return emptyList()
        val file = File(filePath)
        if (!file.exists() || !file.canRead()) return emptyList()
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(filePath)
            var audioTrack = -1
            var format: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val f = extractor.getTrackFormat(i)
                val mime = f.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    audioTrack = i
                    format = f
                    break
                }
            }
            if (audioTrack < 0 || format == null) return emptyList()
            extractor.selectTrack(audioTrack)
            extractor.seekTo(startMs * 1000L, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

            val mime = format.getString(MediaFormat.KEY_MIME)!!
            val codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val bins = 32
            val sumSq = DoubleArray(bins)
            val counts = IntArray(bins)
            val spanUs = ((endMs - startMs) * 1000L).coerceAtLeast(1L)
            val startUs = startMs * 1000L
            val endUs = endMs * 1000L

            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false
            try {
                while (!outputDone) {
                    if (!inputDone) {
                        val inIdx = codec.dequeueInputBuffer(10_000L)
                        if (inIdx >= 0) {
                            val inBuf = codec.getInputBuffer(inIdx)
                            if (inBuf != null) {
                                val read = extractor.readSampleData(inBuf, 0)
                                val pts = extractor.sampleTime
                                if (read < 0 || pts > endUs) {
                                    codec.queueInputBuffer(
                                        inIdx, 0, 0, 0L,
                                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                    )
                                    inputDone = true
                                } else {
                                    codec.queueInputBuffer(inIdx, 0, read, pts, 0)
                                    extractor.advance()
                                }
                            }
                        }
                    }

                    val outIdx = codec.dequeueOutputBuffer(bufferInfo, 10_000L)
                    if (outIdx >= 0) {
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            outputDone = true
                        }
                        val pts = bufferInfo.presentationTimeUs
                        val bin = (((pts - startUs).toDouble() / spanUs) * bins)
                            .toInt()
                            .coerceIn(0, bins - 1)
                        val outBuf = codec.getOutputBuffer(outIdx)
                        if (outBuf != null && bufferInfo.size > 0 && pts >= startUs) {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            val shortBuf = outBuf.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                            var i = 0
                            val n = shortBuf.remaining()
                            while (i < n) {
                                val v = shortBuf.get(i) / 32768.0
                                sumSq[bin] += v * v
                                counts[bin]++
                                i += 8
                            }
                        }
                        codec.releaseOutputBuffer(outIdx, false)
                    }
                }
            } finally {
                codec.stop()
                codec.release()
            }

            val raw = DoubleArray(bins) { idx ->
                if (counts[idx] > 0) sqrt(sumSq[idx] / counts[idx]) else 0.0
            }
            return normalizeVector(raw)
        } finally {
            extractor.release()
        }
    }

    private fun buildSignature(rms: DoubleArray, startSec: Int, endSec: Int): List<Double> {
        val bins = 32
        val span = (endSec - startSec).coerceAtLeast(1)
        val raw = DoubleArray(bins) { b ->
            val a = startSec + (b * span) / bins
            val z = (startSec + ((b + 1) * span) / bins).coerceAtLeast(a + 1).coerceAtMost(endSec)
            var sum = 0.0
            var c = 0
            for (s in a until z) {
                sum += rms[s]
                c++
            }
            if (c > 0) sum / c else 0.0
        }
        return normalizeVector(raw)
    }

    private fun normalizeVector(raw: DoubleArray): List<Double> {
        var normSq = 0.0
        for (v in raw) normSq += v * v
        val norm = sqrt(normSq)
        if (norm < 1e-9) return raw.map { 0.0 }
        return raw.map { it / norm }
    }
}

class AdAnalysisWorker(
    appContext: Context,
    workerParams: WorkerParameters
) : CoroutineWorker(appContext, workerParams) {
    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        val episodeId = inputData.getString("episodeId") ?: return@withContext Result.failure()
        val feedUrl = inputData.getString("feedUrl") ?: ""
        val filePath = inputData.getString("filePath") ?: return@withContext Result.failure()
        val map = AdSkipBridge.analyzeAudioNative(filePath) ?: return@withContext Result.success()
        val json = JSONObject(map).toString()
        AdSkipBridge.savePendingResult(applicationContext, episodeId, feedUrl, filePath, json)
        Result.success()
    }
}
