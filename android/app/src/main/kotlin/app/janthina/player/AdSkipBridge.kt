package app.janthina.player

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer as PlatformSpeechRecognizer
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.Data
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.ForegroundInfo
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.TimeUnit
import kotlin.math.abs
import kotlin.math.sqrt

object AdSkipBridge {
    private const val CHANNEL_NAME = "app.janthina.player/ad_skip"
    private const val PREFS_PENDING = "janthina_ad_skip_pending"
    private const val REQ_RECORD_AUDIO = 4107
    private const val REQ_POST_NOTIFICATIONS = 9412
    private const val PREF_NOTIF_PERM_ASKED = "notif_perm_asked"
    private const val NOTIF_CHANNEL_ANALYSIS = "janthina_ad_analysis"
    private const val NOTIF_CHANNEL_SMART_DL = "janthina_smart_downloads"
    private const val NOTIF_CHANNEL_ALERTS = "janthina_alerts"
    internal const val NOTIF_ID_ANALYSIS = 4108
    internal const val NOTIF_ID_WORKER = 4109
    internal const val NOTIF_ID_SMART_DL = 4110
    private const val PERIODIC_SYNC_WORK = "janthina_charging_podcast_sync"
    private const val PERIODIC_SMART_DL_WORK = "janthina_periodic_smart_downloads"
    private val mainHandler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val channels = mutableMapOf<Int, MethodChannel>()
    private var appContext: Context? = null
    private var currentActivity: Activity? = null
    private var pendingPermResult: MethodChannel.Result? = null
    @Volatile
    internal var isForegroundServiceRunning = false
    @Volatile
    internal var isChargingWorkerActive = false
    @Volatile
    private var activeSweepDeferred: CompletableDeferred<Boolean>? = null
    @Volatile
    private var activeSmartDlDeferred: CompletableDeferred<Boolean>? = null
    @Volatile
    private var lastSmartDlNotifyMs = 0L
    private val sttMutex = Mutex()

    internal fun buildAnalysisNotification(
        context: Context,
        title: String,
        body: String,
        current: Int = 0,
        total: Int = 0,
    ): Notification {
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                NOTIF_CHANNEL_ANALYSIS,
                "Podcast Ad Analysis",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Runs smart podcast sync and ad detection while charging"
                setShowBadge(false)
            }
            mgr.createNotificationChannel(ch)
        }
        return NotificationCompat.Builder(context, NOTIF_CHANNEL_ANALYSIS)
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(android.R.drawable.ic_media_ff)
            .setProgress(total.coerceAtLeast(0), current.coerceAtLeast(0), total <= 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    internal fun postNotificationUpdate(
        context: Context,
        title: String,
        body: String,
        current: Int = 0,
        total: Int = 0,
    ) {
        if (isChargingWorkerActive) {
            try {
                val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                mgr.notify(
                    NOTIF_ID_WORKER,
                    buildAnalysisNotification(context, title, body, current, total),
                )
                return
            } catch (_: Throwable) {
            }
        }
        if (isForegroundServiceRunning) {
            try {
                val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                mgr.notify(
                    NOTIF_ID_ANALYSIS,
                    buildAnalysisNotification(context, title, body, current, total),
                )
                return
            } catch (_: Throwable) {
            }
        }
        try {
            val intent = Intent(context, AdAnalysisForegroundService::class.java).apply {
                action = AdAnalysisForegroundService.ACTION_UPDATE
                putExtra(AdAnalysisForegroundService.EXTRA_TITLE, title)
                putExtra(AdAnalysisForegroundService.EXTRA_BODY, body)
                putExtra(AdAnalysisForegroundService.EXTRA_CURRENT, current)
                putExtra(AdAnalysisForegroundService.EXTRA_TOTAL, total)
            }
            ContextCompat.startForegroundService(context, intent)
        } catch (e: Throwable) {
            Log.w("AdSkipBridge", "startForegroundService fallback to notify", e)
            try {
                val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                mgr.notify(
                    NOTIF_ID_ANALYSIS,
                    buildAnalysisNotification(context, title, body, current, total),
                )
            } catch (_: Throwable) {
            }
        }
    }

    internal fun buildSmartDownloadNotification(
        context: Context,
        title: String,
        body: String,
        current: Int = 0,
        total: Int = 0,
    ): Notification {
        val mgr = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                NOTIF_CHANNEL_SMART_DL,
                "Smart Downloads",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Refreshes smart podcast and music downloads on unmetered Wi-Fi"
                setShowBadge(false)
            }
            mgr.createNotificationChannel(ch)
        }
        val launchIntent = Intent(context, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            NOTIF_ID_SMART_DL,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(context, NOTIF_CHANNEL_SMART_DL)
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentIntent(contentIntent)
            .setProgress(total.coerceAtLeast(0), current.coerceAtLeast(0), total <= 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    private val headlessMutex = Mutex()
    @Volatile
    private var activeHeadlessEngine: FlutterEngine? = null

    private suspend fun createHeadlessEngine(context: Context): FlutterEngine =
        withContext(Dispatchers.Main) {
            val appCtx = context.applicationContext
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(appCtx)
            loader.ensureInitializationComplete(appCtx, null)
            val engine = FlutterEngine(appCtx)
            activeHeadlessEngine = engine
            attach(appCtx, engine)
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault()
            )
            engine
        }

    private suspend fun destroyHeadlessEngine(engine: FlutterEngine) =
        withContext(Dispatchers.Main) {
            if (activeHeadlessEngine === engine) activeHeadlessEngine = null
            channels.remove(System.identityHashCode(engine))
            try {
                engine.destroy()
            } catch (_: Throwable) {
            }
        }

    internal suspend fun dispatchSmartDownload(context: Context): Boolean {
        val deferred = CompletableDeferred<Boolean>()
        activeSmartDlDeferred = deferred
        var createdEngine: FlutterEngine? = null
        return try {
            headlessMutex.withLock {
                if (channels.isEmpty() && currentActivity == null && activeHeadlessEngine == null) {
                    context.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                        .edit()
                        .putBoolean("pending_smart_download", true)
                        .apply()
                    createdEngine = createHeadlessEngine(context)
                } else {
                    mainHandler.post {
                        channels.values.forEach { ch ->
                            try {
                                ch.invokeMethod("onSmartDownloadDue", null)
                            } catch (_: Throwable) {
                            }
                        }
                    }
                }
            }
            withTimeoutOrNull(20 * 60_000L) { deferred.await() } ?: false
        } catch (t: Throwable) {
            Log.w("AdSkipBridge", "dispatchSmartDownload failed: ${t.message}")
            false
        } finally {
            if (activeSmartDlDeferred === deferred) activeSmartDlDeferred = null
            createdEngine?.let { destroyHeadlessEngine(it) }
        }
    }

    internal fun createAnalysisForegroundInfo(context: Context, text: String): ForegroundInfo {
        val notif = buildAnalysisNotification(context, "Janthina", text)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ForegroundInfo(
                NOTIF_ID_WORKER,
                notif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            ForegroundInfo(NOTIF_ID_WORKER, notif)
        }
    }

    internal suspend fun dispatchChargingSweep(context: Context): Boolean {
        val deferred = CompletableDeferred<Boolean>()
        activeSweepDeferred = deferred
        var createdEngine: FlutterEngine? = null
        return try {
            headlessMutex.withLock {
                if (channels.isEmpty() && currentActivity == null && activeHeadlessEngine == null) {
                    context.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                        .edit()
                        .putBoolean("pending_charging_sweep", true)
                        .apply()
                    createdEngine = createHeadlessEngine(context)
                } else {
                    mainHandler.post {
                        channels.values.forEach { ch ->
                            try {
                                ch.invokeMethod("onChargingSweepDue", null)
                            } catch (_: Throwable) {
                            }
                        }
                    }
                }
            }
            withTimeoutOrNull(90 * 60_000L) { deferred.await() } ?: false
        } catch (t: Throwable) {
            Log.w("AdSkipBridge", "dispatchChargingSweep failed: ${t.message}")
            false
        } finally {
            if (activeSweepDeferred === deferred) activeSweepDeferred = null
            createdEngine?.let { destroyHeadlessEngine(it) }
        }
    }

    fun attachActivity(activity: Activity) {
        currentActivity = activity
    }

    fun detachActivity(activity: Activity) {
        if (currentActivity === activity) {
            currentActivity = null
        }
    }

    fun ensureNotificationPermission(activity: Activity) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val prefs = activity.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
        if (prefs.getBoolean(PREF_NOTIF_PERM_ASKED, false)) return
        prefs.edit().putBoolean(PREF_NOTIF_PERM_ASKED, true).apply()
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQ_POST_NOTIFICATIONS,
        )
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode == REQ_POST_NOTIFICATIONS) return true
        if (requestCode != REQ_RECORD_AUDIO) return false
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        val pending = pendingPermResult
        pendingPermResult = null
        mainHandler.post { pending?.success(granted) }
        return true
    }

    fun attach(context: Context, engine: FlutterEngine) {
        appContext = context.applicationContext
        val staleHeadless = activeHeadlessEngine
        if (staleHeadless != null && staleHeadless !== engine) {
            activeHeadlessEngine = null
            mainHandler.post {
                channels.remove(System.identityHashCode(staleHeadless))
                try {
                    staleHeadless.destroy()
                } catch (_: Throwable) {
                }
            }
        }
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
                    val statusStr = AdSkipAiDelegate.checkAiCoreStatus()
                    mainHandler.post { result.success(statusStr) }
                }
            }

            "testGeminiNano" -> {
                scope.launch {
                    val output = AdSkipAiDelegate.testGeminiNano()
                    mainHandler.post { result.success(output) }
                }
            }

            "downloadAiCoreModel" -> {
                scope.launch {
                    val ok = AdSkipAiDelegate.downloadAiCoreModel()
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
                    val text = AdSkipAiDelegate.analyzeTranscriptWithGeminiNano(prompt)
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

            "checkSpeechStatus" -> {
                scope.launch {
                    val resp = AdSkipAiDelegate.checkSpeechStatus(ctx)
                    mainHandler.post { result.success(resp) }
                }
            }

            "ensureSpeechPermission" -> {
                if (ctx == null) {
                    result.success(false)
                    return
                }
                val granted = ContextCompat.checkSelfPermission(
                    ctx,
                    Manifest.permission.RECORD_AUDIO,
                ) == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    result.success(true)
                    return
                }
                val act = currentActivity
                if (act == null) {
                    result.success(false)
                    return
                }
                pendingPermResult?.success(false)
                pendingPermResult = result
                mainHandler.post {
                    ActivityCompat.requestPermissions(
                        act,
                        arrayOf(Manifest.permission.RECORD_AUDIO),
                        REQ_RECORD_AUDIO,
                    )
                }
            }

            "transcribeAudioWindow" -> {
                val filePath = call.argument<String>("filePath") ?: ""
                val startMs = call.argument<Int>("startMs") ?: 0
                val durationMs = call.argument<Int>("durationMs") ?: 20_000
                scope.launch {
                    val resp = transcribeAudioWindowNative(filePath, startMs, durationMs)
                    mainHandler.post { result.success(resp) }
                }
            }

            "transcribeAudioFull" -> {
                val filePath = call.argument<String>("filePath") ?: ""
                val durationMs = call.argument<Int>("durationMs") ?: 0
                val chunkMs = call.argument<Int>("chunkMs") ?: 30_000
                val maxDurationMs = call.argument<Int>("maxDurationMs") ?: 6 * 60 * 60 * 1000
                val episodeTitle = call.argument<String>("episodeTitle") ?: ""
                val notificationPrefix = call.argument<String>("notificationPrefix") ?: ""
                scope.launch {
                    val resp = transcribeAudioFullNative(
                        filePath = filePath,
                        durationMs = durationMs,
                        chunkMs = chunkMs,
                        maxDurationMs = maxDurationMs,
                        episodeTitle = episodeTitle,
                        notificationPrefix = notificationPrefix,
                    )
                    mainHandler.post { result.success(resp) }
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

            "schedulePeriodicChargingSync" -> {
                if (ctx == null) {
                    result.success(false)
                    return
                }
                val constraints = Constraints.Builder()
                    .setRequiresCharging(true)
                    .setRequiresBatteryNotLow(true)
                    .setRequiredNetworkType(NetworkType.UNMETERED)
                    .build()
                val req = PeriodicWorkRequestBuilder<ChargingPodcastSyncWorker>(
                    2,
                    TimeUnit.HOURS,
                )
                    .setConstraints(constraints)
                    .build()
                WorkManager.getInstance(ctx).enqueueUniquePeriodicWork(
                    PERIODIC_SYNC_WORK,
                    ExistingPeriodicWorkPolicy.UPDATE,
                    req,
                )
                result.success(true)
            }

            "isCharging" -> {
                val charging = if (ctx == null) {
                    false
                } else {
                    val bm = ctx.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                    bm.isCharging
                }
                result.success(charging)
            }

            "consumePendingChargingSweep" -> {
                if (ctx == null) {
                    result.success(false)
                    return
                }
                val prefs = ctx.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                val pending = prefs.getBoolean("pending_charging_sweep", false)
                if (pending) prefs.edit().remove("pending_charging_sweep").apply()
                result.success(pending)
            }

            "consumePendingSmartDownload" -> {
                if (ctx == null) {
                    result.success(false)
                    return
                }
                val prefs = ctx.getSharedPreferences(PREFS_PENDING, Context.MODE_PRIVATE)
                val pending = prefs.getBoolean("pending_smart_download", false)
                if (pending) prefs.edit().remove("pending_smart_download").apply()
                result.success(pending)
            }

            "notifyChargingSweepComplete" -> {
                activeSweepDeferred?.complete(true)
                result.success(true)
            }

            "isUnmeteredNetwork" -> {
                val unmetered = if (ctx == null) {
                    false
                } else {
                    val cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
                    val net = cm.activeNetwork
                    val caps = if (net != null) cm.getNetworkCapabilities(net) else null
                    caps != null && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
                }
                result.success(unmetered)
            }

            "schedulePeriodicSmartDownloads" -> {
                if (ctx == null) {
                    result.success(false)
                    return
                }
                val enabled = call.argument<Boolean>("enabled") ?: true
                val wm = WorkManager.getInstance(ctx)
                if (!enabled) {
                    wm.cancelUniqueWork(PERIODIC_SMART_DL_WORK)
                    result.success(true)
                    return
                }
                val constraints = Constraints.Builder()
                    .setRequiredNetworkType(NetworkType.UNMETERED)
                    .setRequiresBatteryNotLow(true)
                    .build()
                val req = PeriodicWorkRequestBuilder<SmartDownloadWorker>(
                    6,
                    TimeUnit.HOURS,
                )
                    .setConstraints(constraints)
                    .build()
                wm.enqueueUniquePeriodicWork(
                    PERIODIC_SMART_DL_WORK,
                    ExistingPeriodicWorkPolicy.UPDATE,
                    req,
                )
                result.success(true)
            }

            "updateSmartDownloadNotification" -> {
                if (ctx != null) {
                    currentActivity?.let { act ->
                        mainHandler.post { ensureNotificationPermission(act) }
                    }
                    val title = call.argument<String>("title") ?: "Smart Downloads"
                    val body = call.argument<String>("body") ?: ""
                    val current = call.argument<Int>("current") ?: 0
                    val total = call.argument<Int>("total") ?: 0
                    val now = System.currentTimeMillis()
                    val force = total == 0 || current == 0 || current >= total
                    if (force || now - lastSmartDlNotifyMs >= 400L) {
                        lastSmartDlNotifyMs = now
                        try {
                            val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            mgr.notify(
                                NOTIF_ID_SMART_DL,
                                buildSmartDownloadNotification(ctx, title, body, current, total),
                            )
                        } catch (_: Throwable) {
                        }
                    }
                }
                result.success(true)
            }

            "stopSmartDownloadNotification" -> {
                if (ctx != null) {
                    try {
                        val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        mgr.cancel(NOTIF_ID_SMART_DL)
                    } catch (_: Throwable) {
                    }
                }
                result.success(true)
            }

            "showAlertNotification" -> {
                if (ctx != null) {
                    currentActivity?.let { act ->
                        mainHandler.post { ensureNotificationPermission(act) }
                    }
                    val id = call.argument<Int>("id") ?: (System.currentTimeMillis() and 0x7FFFFFFF).toInt()
                    val title = call.argument<String>("title") ?: "Janthina"
                    val body = call.argument<String>("body") ?: ""
                    try {
                        val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val ch = NotificationChannel(
                                NOTIF_CHANNEL_ALERTS,
                                "Releases & Requests",
                                NotificationManager.IMPORTANCE_DEFAULT,
                            ).apply {
                                description = "Alerts for new releases from followed artists and completed media requests"
                            }
                            mgr.createNotificationChannel(ch)
                        }
                        val launchIntent = Intent(ctx, MainActivity::class.java).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                        }
                        val contentIntent = PendingIntent.getActivity(
                            ctx,
                            id,
                            launchIntent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                        )
                        val notif = NotificationCompat.Builder(ctx, NOTIF_CHANNEL_ALERTS)
                            .setContentTitle(title)
                            .setContentText(body)
                            .setSmallIcon(android.R.drawable.ic_popup_reminder)
                            .setContentIntent(contentIntent)
                            .setAutoCancel(true)
                            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                            .build()
                        mgr.notify(id, notif)
                    } catch (_: Throwable) {
                    }
                }
                result.success(true)
            }

            "notifySmartDownloadComplete" -> {
                activeSmartDlDeferred?.complete(true)
                result.success(true)
            }

            "updateAnalysisNotification" -> {
                if (ctx != null) {
                    val title = call.argument<String>("title") ?: "Analyzing podcast ads"
                    val body = call.argument<String>("body") ?: ""
                    val current = call.argument<Int>("current") ?: 0
                    val total = call.argument<Int>("total") ?: 0
                    postNotificationUpdate(ctx, title, body, current, total)
                }
                result.success(true)
            }

            "stopAnalysisNotification" -> {
                scope.launch {
                    sttMutex.withLock { AdSkipAiDelegate.closeCachedSpeechRecognizer() }
                }
                if (ctx != null) {
                    try {
                        val intent = Intent(ctx, AdAnalysisForegroundService::class.java).apply {
                            action = AdAnalysisForegroundService.ACTION_STOP
                        }
                        ctx.startService(intent)
                    } catch (_: Throwable) {
                    }
                    try {
                        val mgr = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        mgr.cancel(NOTIF_ID_ANALYSIS)
                    } catch (_: Throwable) {
                    }
                }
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

            // Fast seek-sampled decoding every 5 seconds (up to 100 min = 1200 buckets).
            // Decoding 2-3 frames per step takes ~5-10s instead of 3+ min for a 76-min MP3.
            val totalSeconds = (durationMs / 1000).coerceAtLeast(1)
            val buckets = ((totalSeconds + 4) / 5).coerceIn(1, 1200)
            val rmsPer5Sec = DoubleArray(buckets)
            val zcrPer5Sec = DoubleArray(buckets)

            val mime = format.getString(MediaFormat.KEY_MIME)!!
            var codec: MediaCodec? = null
            try {
                codec = MediaCodec.createDecoderByType(mime)
                codec.configure(format, null, null, 0)
                codec.start()
                val bufferInfo = MediaCodec.BufferInfo()
                for (b in 0 until buckets) {
                    val seekUs = b * 5_000_000L
                    extractor.seekTo(seekUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
                    codec.flush()

                    var sumSq = 0.0
                    var zc = 0
                    var count = 0
                    var prev = 0.0
                    var queued = 0
                    var drained = 0
                    var inputEos = false
                    var emptyIterations = 0
                    var totalIterations = 0
                    while (queued < 3 && drained < 3 && emptyIterations < 100 && totalIterations < 300) {
                        totalIterations++
                        var progressed = false
                        if (queued < 3 && !inputEos) {
                            val inIdx = codec.dequeueInputBuffer(5_000L)
                            if (inIdx >= 0) {
                                val inBuf = codec.getInputBuffer(inIdx)
                                if (inBuf != null) {
                                    val read = extractor.readSampleData(inBuf, 0)
                                    if (read < 0) {
                                        codec.queueInputBuffer(
                                            inIdx,
                                            0,
                                            0,
                                            0L,
                                            MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                                        )
                                        inputEos = true
                                        progressed = true
                                    } else {
                                        codec.queueInputBuffer(inIdx, 0, read, extractor.sampleTime, 0)
                                        extractor.advance()
                                        queued++
                                        progressed = true
                                    }
                                }
                            }
                        }
                        val outIdx = codec.dequeueOutputBuffer(bufferInfo, 5_000L)
                        if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                            progressed = true
                        } else if (outIdx >= 0) {
                            progressed = true
                            val outBuf = codec.getOutputBuffer(outIdx)
                            if (outBuf != null && bufferInfo.size > 0) {
                                outBuf.position(bufferInfo.offset)
                                outBuf.limit(bufferInfo.offset + bufferInfo.size)
                                val shortBuf = outBuf.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                                var i = 0
                                val n = shortBuf.remaining()
                                while (i < n) {
                                    val v = shortBuf.get(i) / 32768.0
                                    sumSq += v * v
                                    if ((v >= 0 && prev < 0) || (v < 0 && prev >= 0)) zc++
                                    prev = v
                                    count++
                                    i += 4 * channels
                                }
                            }
                            val outputEos = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                            codec.releaseOutputBuffer(outIdx, false)
                            drained++
                            if (outputEos) break
                        }
                        if (progressed) {
                            emptyIterations = 0
                        } else {
                            emptyIterations++
                            if (inputEos && queued == 0) break
                        }
                    }
                    if (count > 0) {
                        rmsPer5Sec[b] = sqrt(sumSq / count)
                        zcrPer5Sec[b] = zc.toDouble() / count
                    }
                }
            } finally {
                try { codec?.stop() } catch (_: Throwable) {}
                try { codec?.release() } catch (_: Throwable) {}
            }

            val silenceBoundaries = mutableListOf<Int>()
            val musicBoundaries = mutableListOf<Int>()
            var inSilence = false
            for (b in 0 until buckets) {
                if (rmsPer5Sec[b] < 0.015) {
                    if (!inSilence) {
                        silenceBoundaries.add(b * 5000)
                        inSilence = true
                    }
                } else {
                    inSilence = false
                }
                if (b > 0 && abs(rmsPer5Sec[b] - rmsPer5Sec[b - 1]) > 0.09 &&
                    abs(zcrPer5Sec[b] - zcrPer5Sec[b - 1]) > 0.04
                ) {
                    musicBoundaries.add(b * 5000)
                }
            }

            // Build 32-bin normalized energy windows for fast fingerprint matching.
            val candidateBuckets = linkedSetOf<Int>()
            var tb = 0
            while (tb < minOf(36, buckets)) {
                candidateBuckets.add(tb)
                tb += 6
            }
            val tailBucket = (buckets - 36).coerceAtLeast(0)
            tb = tailBucket
            while (tb < buckets) {
                candidateBuckets.add(tb)
                tb += 6
            }
            for (bMs in (silenceBoundaries + musicBoundaries).take(40)) {
                candidateBuckets.add((bMs / 5000).coerceIn(0, buckets - 1))
            }

            val windows = mutableListOf<Map<String, Any?>>()
            for (startB in candidateBuckets.take(60)) {
                val endB = (startB + 6).coerceAtMost(buckets)
                if (endB - startB < 2) continue
                val sig = buildSignature(rmsPer5Sec, startB, endB)
                windows.add(
                    hashMapOf(
                        "startMs" to startB * 5000,
                        "endMs" to endB * 5000,
                        "signature" to sig
                    )
                )
            }

            return hashMapOf(
                "durationMs" to durationMs,
                "silenceBoundariesMs" to silenceBoundaries.take(100),
                "musicBoundariesMs" to musicBoundaries.take(100),
                "rmsPer5Sec" to rmsPer5Sec.toList(),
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
            var codec: MediaCodec? = null

            val bins = 32
            val sumSq = DoubleArray(bins)
            val counts = IntArray(bins)
            val spanUs = ((endMs - startMs) * 1000L).coerceAtLeast(1L)
            val startUs = startMs * 1000L
            val endUs = endMs * 1000L

            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false
            var emptyIterations = 0
            var totalIterations = 0
            try {
                codec = MediaCodec.createDecoderByType(mime)
                codec.configure(format, null, null, 0)
                codec.start()
                while (!outputDone && emptyIterations < 250 && totalIterations < 50_000) {
                    totalIterations++
                    var progressed = false
                    if (!inputDone) {
                        val inIdx = codec.dequeueInputBuffer(10_000L)
                        if (inIdx >= 0) {
                            progressed = true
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
                    if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        progressed = true
                    } else if (outIdx >= 0) {
                        progressed = true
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
                    if (progressed) {
                        emptyIterations = 0
                    } else {
                        emptyIterations++
                    }
                }
            } finally {
                try { codec?.stop() } catch (_: Throwable) {}
                try { codec?.release() } catch (_: Throwable) {}
            }

            val raw = DoubleArray(bins) { idx ->
                if (counts[idx] > 0) sqrt(sumSq[idx] / counts[idx]) else 0.0
            }
            return normalizeVector(raw)
        } finally {
            extractor.release()
        }
    }

    private suspend fun transcribeAudioWindowNative(
        filePath: String,
        startMs: Int,
        durationMs: Int,
    ): Map<String, Any?> {
        val ctx = appContext ?: return hashMapOf(
            "ok" to false,
            "text" to "",
            "mode" to "none",
            "error" to "no_context",
        )
        val outFile = File(ctx.cacheDir, "stt_window_${System.nanoTime()}.pcm")
        try {
            val decoded = decodeWindowTo16kMonoPcmFile(filePath, startMs, durationMs, outFile)
            if (!decoded || !outFile.exists() || outFile.length() == 0L) {
                return hashMapOf(
                    "ok" to false,
                    "text" to "",
                    "mode" to "none",
                    "error" to "decode_failed",
                )
            }
            return transcribePcmFile(outFile, durationMs)
        } catch (e: Throwable) {
            Log.w("AdSkipBridge", "transcribeAudioWindow failed", e)
            return hashMapOf(
                "ok" to false,
                "text" to "",
                "mode" to "none",
                "error" to "${e.javaClass.simpleName}:${e.message ?: ""}",
            )
        } finally {
            try { outFile.delete() } catch (_: Throwable) {}
        }
    }

    private suspend fun transcribePcmFile(pcmFile: File, durationMs: Int): Map<String, Any?> {
        val (mlkitResult, mlkitErr) = sttMutex.withLock {
            AdSkipAiDelegate.transcribePcmWithMlKit(pcmFile, durationMs)
        }
        if (mlkitResult != null) return mlkitResult
        var lastErr: String? = mlkitErr

        val ctx = appContext
        if (ctx != null &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            PlatformSpeechRecognizer.isOnDeviceRecognitionAvailable(ctx)
        ) {
            val (platformText, platformErr) = transcribeWithPlatformOnDeviceRecognizer(
                ctx,
                pcmFile,
                durationMs,
            )
            if (platformText.isNotEmpty()) {
                return hashMapOf(
                    "ok" to true,
                    "text" to platformText,
                    "mode" to "platform_on_device",
                    "bytes" to pcmFile.length(),
                    "error" to platformErr,
                )
            }
            if (platformErr != null) {
                lastErr = "mlkit=($lastErr) platform=($platformErr)"
            }
        }
        return hashMapOf(
            "ok" to false,
            "text" to "",
            "mode" to "none",
            "bytes" to pcmFile.length(),
            "error" to (lastErr ?: "speech_unavailable"),
        )
    }

    private data class DecodedChunk(
        val index: Int,
        val startMs: Int,
        val durationMs: Int,
        val file: File?,
        val silent: Boolean,
    )

    private suspend fun transcribeAudioFullNative(
        filePath: String,
        durationMs: Int,
        chunkMs: Int,
        maxDurationMs: Int,
        episodeTitle: String,
        notificationPrefix: String,
    ): Map<String, Any?> {
        val ctx = appContext ?: return hashMapOf(
            "cues" to emptyList<Map<String, Any?>>(),
            "firstError" to "no_context",
            "chunksProcessed" to 0,
            "silentSkipped" to 0,
        )
        val audioFile = File(filePath)
        if (!audioFile.exists() || !audioFile.canRead() || durationMs <= 0 || chunkMs <= 0) {
            return hashMapOf(
                "cues" to emptyList<Map<String, Any?>>(),
                "firstError" to "invalid_audio_file",
                "chunksProcessed" to 0,
                "silentSkipped" to 0,
            )
        }
        val limitMs = minOf(durationMs, maxDurationMs).coerceAtLeast(1)
        val totalChunks = ((limitMs - 3000 + chunkMs - 1) / chunkMs).coerceAtLeast(1)
        val bytesPerSec = 16_000L * 2L
        val chunkTargetBytes = (chunkMs.toLong() * bytesPerSec) / 1000L
        val minChunkBytes = ((chunkMs - 6000).coerceAtLeast(10_000).toLong() * bytesPerSec) / 1000L
        val maxChunkBytes = ((chunkMs + 4000).toLong() * bytesPerSec) / 1000L
        val trailingPadBytes = (800L * bytesPerSec) / 1000L
        val pauseWindowSamples = (200L * 16_000L) / 1000L
        val channel = Channel<DecodedChunk>(capacity = 3)
        val cues = mutableListOf<Map<String, Any?>>()
        var firstError: String? = null
        var processed = 0
        var silentSkipped = 0

        val producer = scope.launch(Dispatchers.IO) {
            val extractor = MediaExtractor()
            var codec: MediaCodec? = null
            var curFile: File? = null
            var curFos: FileOutputStream? = null
            var curIdx = 0
            var curWritten = 0L
            var curStartMs = 0
            var totalBytesWritten = 0L
            var curSumSq = 0.0
            var curSamples = 0L
            var blockSumSq = 0.0
            var blockSamples = 0L
            var pauseDetected = false

            suspend fun finishCurrentChunk(isFinal: Boolean) {
                val f = curFile ?: return
                val fos = curFos
                curFile = null
                curFos = null
                val startMs = curStartMs
                val actualMs = ((curWritten * 1000L) / bytesPerSec).toInt()
                val written = curWritten
                val samples = curSamples
                val sumSq = curSumSq
                curWritten = 0L
                curSumSq = 0.0
                curSamples = 0L
                blockSumSq = 0.0
                blockSamples = 0L
                pauseDetected = false
                curStartMs = ((totalBytesWritten * 1000L) / bytesPerSec).toInt()
                if (isFinal && actualMs < 3000 && curIdx > 0) {
                    try { fos?.close() } catch (_: Throwable) {}
                    try { f.delete() } catch (_: Throwable) {}
                    return
                }
                if (written <= 0L) {
                    try { fos?.close() } catch (_: Throwable) {}
                    try { f.delete() } catch (_: Throwable) {}
                    return
                }
                val rms = if (samples > 0L) sqrt(sumSq / samples) else 0.0
                val isSilent = rms < 0.005
                if (isSilent) {
                    try { fos?.close() } catch (_: Throwable) {}
                    try { f.delete() } catch (_: Throwable) {}
                    channel.send(DecodedChunk(curIdx, startMs, actualMs.coerceAtLeast(1000), null, true))
                } else {
                    try {
                        // Append ~800ms of trailing silence so ML Kit flushes the final sentence.
                        fos?.write(ByteArray(trailingPadBytes.toInt()))
                        fos?.flush()
                    } catch (_: Throwable) {
                    }
                    try { fos?.close() } catch (_: Throwable) {}
                    channel.send(DecodedChunk(curIdx, startMs, actualMs.coerceAtLeast(1000), f, false))
                }
                curIdx++
            }

            fun openNextChunk(): FileOutputStream {
                val f = File(ctx.cacheDir, "stt_full_${System.nanoTime()}_${curIdx}.pcm")
                curFile = f
                val fos = FileOutputStream(f)
                curFos = fos
                curWritten = 0L
                curSumSq = 0.0
                curSamples = 0L
                return fos
            }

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
                if (audioTrack < 0 || format == null) {
                    firstError = "no_audio_track"
                    return@launch
                }
                extractor.selectTrack(audioTrack)
                var sampleRate = if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                    format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                } else {
                    44100
                }
                var channels = if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                    format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                } else {
                    1
                }
                val mime = format.getString(MediaFormat.KEY_MIME)!!
                codec = MediaCodec.createDecoderByType(mime)
                codec.configure(format, null, null, 0)
                codec.start()

                val targetRate = 16_000.0
                val limitUs = limitMs.toLong() * 1000L
                var resamplePhase = 0.0
                val outByteBuf = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
                val bufferInfo = MediaCodec.BufferInfo()
                var inputDone = false
                var outputDone = false
                var emptyIterations = 0
                var totalIterations = 0
                var fos = openNextChunk()

                while (!outputDone && curIdx < totalChunks + 1 && emptyIterations < 250 && totalIterations < 500_000) {
                    totalIterations++
                    var progressed = false
                    if (!inputDone) {
                        val inIdx = codec.dequeueInputBuffer(10_000L)
                        if (inIdx >= 0) {
                            progressed = true
                            val inBuf = codec.getInputBuffer(inIdx)
                            if (inBuf != null) {
                                val read = extractor.readSampleData(inBuf, 0)
                                val pts = extractor.sampleTime
                                if (read < 0 || pts > limitUs) {
                                    codec.queueInputBuffer(
                                        inIdx, 0, 0, 0L,
                                        MediaCodec.BUFFER_FLAG_END_OF_STREAM,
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
                    if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        progressed = true
                        val outFmt = codec.outputFormat
                        if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                            sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        }
                        if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                            channels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        }
                    } else if (outIdx >= 0) {
                        progressed = true
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            outputDone = true
                        }
                        val outBuf = codec.getOutputBuffer(outIdx)
                        if (outBuf != null && bufferInfo.size > 0) {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            val shortBuf = outBuf.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                            val totalShorts = shortBuf.remaining()
                            val ch = channels.coerceAtLeast(1)
                            val frameCount = totalShorts / ch
                            if (frameCount > 0) {
                                val mono = FloatArray(frameCount)
                                var f = 0
                                while (f < frameCount) {
                                    var sum = 0f
                                    val base = f * ch
                                    for (c in 0 until ch) {
                                        sum += shortBuf.get(base + c).toFloat()
                                    }
                                    mono[f] = sum / ch
                                    f++
                                }
                                val step = sampleRate.toDouble() / targetRate
                                outByteBuf.clear()
                                while (resamplePhase < frameCount) {
                                    val idx0 = resamplePhase.toInt()
                                    val frac = (resamplePhase - idx0).toFloat()
                                    val s0 = mono[idx0]
                                    val s1 = if (idx0 + 1 < frameCount) mono[idx0 + 1] else s0
                                    val sampleInt = (s0 + (s1 - s0) * frac)
                                        .toInt()
                                        .coerceIn(-32768, 32767)
                                    val norm = sampleInt / 32768.0
                                    val sq = norm * norm
                                    curSumSq += sq
                                    curSamples++
                                    blockSumSq += sq
                                    blockSamples++
                                    if (blockSamples >= pauseWindowSamples) {
                                        val bRms = sqrt(blockSumSq / blockSamples)
                                        if (curWritten >= minChunkBytes && bRms < 0.015) {
                                            pauseDetected = true
                                        }
                                        blockSumSq = 0.0
                                        blockSamples = 0L
                                    }
                                    if (outByteBuf.remaining() < 2) {
                                        val len = outByteBuf.position()
                                        fos.write(outByteBuf.array(), 0, len)
                                        curWritten += len
                                        totalBytesWritten += len
                                        outByteBuf.clear()
                                        if ((pauseDetected && curWritten >= minChunkBytes) ||
                                            curWritten >= maxChunkBytes
                                        ) {
                                            finishCurrentChunk(false)
                                            if (curStartMs >= limitMs) {
                                                outputDone = true
                                                break
                                            }
                                            fos = openNextChunk()
                                        }
                                    }
                                    outByteBuf.putShort(sampleInt.toShort())
                                    resamplePhase += step
                                }
                                resamplePhase -= frameCount
                                val len = outByteBuf.position()
                                if (len > 0 && curFos != null) {
                                    fos.write(outByteBuf.array(), 0, len)
                                    curWritten += len
                                    totalBytesWritten += len
                                    if ((pauseDetected && curWritten >= minChunkBytes) ||
                                        curWritten >= maxChunkBytes
                                    ) {
                                        finishCurrentChunk(false)
                                        if (curStartMs < limitMs && !outputDone) {
                                            fos = openNextChunk()
                                        } else {
                                            outputDone = true
                                        }
                                    }
                                }
                            }
                        }
                        codec.releaseOutputBuffer(outIdx, false)
                    }
                    if (!isActive) break
                    if (progressed) {
                        emptyIterations = 0
                    } else {
                        emptyIterations++
                    }
                }
                finishCurrentChunk(true)
            } catch (e: Throwable) {
                Log.w("AdSkipBridge", "transcribeAudioFullNative producer failed", e)
                if (firstError == null) firstError = "${e.javaClass.simpleName}:${e.message ?: ""}"
            } finally {
                try { curFos?.close() } catch (_: Throwable) {}
                try { curFile?.delete() } catch (_: Throwable) {}
                try { codec?.stop() } catch (_: Throwable) {}
                try { codec?.release() } catch (_: Throwable) {}
                try { extractor.release() } catch (_: Throwable) {}
                channel.close()
            }
        }

        try {
            for (chunk in channel) {
                processed++
                val stepNum = (chunk.index + 1).coerceAtMost(totalChunks)
                postNotificationUpdate(
                    ctx,
                    "${notificationPrefix}Transcribing $stepNum/$totalChunks",
                    episodeTitle,
                    stepNum,
                    totalChunks,
                )
                mainHandler.post {
                    val payload = hashMapOf<String, Any>(
                        "current" to stepNum,
                        "total" to totalChunks,
                        "phase" to "Transcribing $stepNum/$totalChunks",
                    )
                    for (ch in channels.values.toList()) {
                        try {
                            ch.invokeMethod("onAnalysisProgress", payload)
                        } catch (_: Throwable) {
                        }
                    }
                }
                if (chunk.silent || chunk.file == null) {
                    silentSkipped++
                    continue
                }
                val res = try {
                    transcribePcmFile(chunk.file, chunk.durationMs)
                } finally {
                    try { chunk.file.delete() } catch (_: Throwable) {}
                }
                val ok = res["ok"] as? Boolean ?: false
                val text = (res["text"] as? String)?.trim().orEmpty()
                @Suppress("UNCHECKED_CAST")
                val rawUtterances = (res["utterances"] as? List<String>)?.map { it.trim() }?.filter { it.isNotEmpty() }.orEmpty()
                if (!ok && text.isEmpty()) {
                    if (firstError == null) firstError = res["error"] as? String
                } else if (rawUtterances.size >= 2) {
                    val totalChars = rawUtterances.sumOf { it.length.coerceAtLeast(1) }
                    var cumChars = 0
                    for (u in rawUtterances) {
                        val uStartMs = chunk.startMs + ((cumChars.toLong() * chunk.durationMs) / totalChars).toInt()
                        cues.add(
                            hashMapOf(
                                "startMs" to uStartMs,
                                "text" to u,
                            ),
                        )
                        cumChars += u.length.coerceAtLeast(1)
                    }
                } else if (text.isNotEmpty()) {
                    val sentences = if (text.length > 180) {
                        text.split(Regex("(?<=[.!?])\\s+")).map { it.trim() }.filter { it.isNotEmpty() }
                    } else {
                        emptyList()
                    }
                    if (sentences.size >= 2) {
                        val totalChars = sentences.sumOf { it.length.coerceAtLeast(1) }
                        var cumChars = 0
                        for (s in sentences) {
                            val sStartMs = chunk.startMs + ((cumChars.toLong() * chunk.durationMs) / totalChars).toInt()
                            cues.add(
                                hashMapOf(
                                    "startMs" to sStartMs,
                                    "text" to s,
                                ),
                            )
                            cumChars += s.length.coerceAtLeast(1)
                        }
                    } else {
                        cues.add(
                            hashMapOf(
                                "startMs" to chunk.startMs,
                                "text" to text,
                            ),
                        )
                    }
                }
            }
        } finally {
            producer.cancel()
            while (true) {
                val leftover = channel.tryReceive().getOrNull() ?: break
                try { leftover.file?.delete() } catch (_: Throwable) {}
            }
            sttMutex.withLock { AdSkipAiDelegate.closeCachedSpeechRecognizer() }
        }

        return hashMapOf(
            "cues" to cues,
            "firstError" to firstError,
            "chunksProcessed" to processed,
            "silentSkipped" to silentSkipped,
        )
    }

    private suspend fun transcribeWithPlatformOnDeviceRecognizer(
        context: Context,
        pcmFile: File,
        durationMs: Int,
    ): Pair<String, String?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return "" to "api_below_33"
        }
        val deferred = CompletableDeferred<Pair<String, String?>>()
        var recognizer: PlatformSpeechRecognizer? = null
        var pfd: ParcelFileDescriptor? = null
        val timeoutMs = (durationMs.toLong() + 15_000L).coerceIn(25_000L, 60_000L)
        withContext(Dispatchers.Main) {
            try {
                recognizer = PlatformSpeechRecognizer.createOnDeviceSpeechRecognizer(context)
                pfd = ParcelFileDescriptor.open(pcmFile, ParcelFileDescriptor.MODE_READ_ONLY)
                var lastPartial = ""
                recognizer?.setRecognitionListener(object : RecognitionListener {
                    override fun onReadyForSpeech(params: Bundle?) {}
                    override fun onBeginningOfSpeech() {}
                    override fun onRmsChanged(rmsdB: Float) {}
                    override fun onBufferReceived(buffer: ByteArray?) {}
                    override fun onEndOfSpeech() {}
                    override fun onEvent(eventType: Int, params: Bundle?) {}
                    override fun onPartialResults(partialResults: Bundle?) {
                        val list = partialResults
                            ?.getStringArrayList(PlatformSpeechRecognizer.RESULTS_RECOGNITION)
                        val t = list?.firstOrNull()?.trim().orEmpty()
                        if (t.isNotEmpty()) lastPartial = t
                    }
                    override fun onResults(results: Bundle?) {
                        val list = results
                            ?.getStringArrayList(PlatformSpeechRecognizer.RESULTS_RECOGNITION)
                        val t = list?.firstOrNull()?.trim().orEmpty()
                        val best = t.ifEmpty { lastPartial }
                        if (!deferred.isCompleted) deferred.complete(best to null)
                    }
                    override fun onError(error: Int) {
                        if (!deferred.isCompleted) {
                            deferred.complete(lastPartial to "error_code_$error")
                        }
                    }
                })
                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                    )
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, pfd)
                    putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, 16000)
                    putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1)
                    putExtra(
                        RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING,
                        AudioFormat.ENCODING_PCM_16BIT,
                    )
                }
                Log.i(
                    "AdSkipBridge",
                    "Platform STT start bytes=${pcmFile.length()} timeout=${timeoutMs}ms",
                )
                recognizer?.startListening(intent)
            } catch (e: Throwable) {
                if (!deferred.isCompleted) {
                    deferred.complete("" to "${e.javaClass.simpleName}:${e.message ?: ""}")
                }
            }
        }
        val res = try {
            withTimeoutOrNull(timeoutMs) { deferred.await() } ?: ("" to "timeout")
        } finally {
            withContext(Dispatchers.Main) {
                try { recognizer?.destroy() } catch (_: Throwable) {}
                try { pfd?.close() } catch (_: Throwable) {}
            }
        }
        Log.i(
            "AdSkipBridge",
            "Platform STT done len=${res.first.length} err=${res.second} text=\"${res.first.take(60)}\"",
        )
        return res
    }

    private fun decodeWindowTo16kMonoPcmFile(
        filePath: String,
        startMs: Int,
        durationMs: Int,
        outFile: File,
    ): Boolean {
        val file = File(filePath)
        if (!file.exists() || !file.canRead() || durationMs <= 0) return false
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
            if (audioTrack < 0 || format == null) return false
            extractor.selectTrack(audioTrack)
            val startUs = startMs.coerceAtLeast(0).toLong() * 1000L
            val endUs = (startMs.coerceAtLeast(0) + durationMs).toLong() * 1000L
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)

            var sampleRate = if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                44100
            }
            var channels = if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            } else {
                1
            }

            val mime = format.getString(MediaFormat.KEY_MIME)!!
            var codec: MediaCodec? = null

            val targetRate = 16_000.0
            var resamplePhase = 0.0
            val outByteBuf = ByteBuffer.allocate(8192).order(ByteOrder.LITTLE_ENDIAN)
            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false
            val maxBytes = ((durationMs.toLong() * 16_000L * 2L) / 1000L) + 32_000L
            var totalWritten = 0L
            var emptyIterations = 0
            var totalIterations = 0

            FileOutputStream(outFile).use { fos ->
                try {
                    codec = MediaCodec.createDecoderByType(mime)
                    codec.configure(format, null, null, 0)
                    codec.start()
                    while (!outputDone && totalWritten < maxBytes && emptyIterations < 250 && totalIterations < 100_000) {
                        totalIterations++
                        var progressed = false
                        if (!inputDone) {
                            val inIdx = codec.dequeueInputBuffer(10_000L)
                            if (inIdx >= 0) {
                                progressed = true
                                val inBuf = codec.getInputBuffer(inIdx)
                                if (inBuf != null) {
                                    val read = extractor.readSampleData(inBuf, 0)
                                    val pts = extractor.sampleTime
                                    if (read < 0 || pts > endUs) {
                                        codec.queueInputBuffer(
                                            inIdx, 0, 0, 0L,
                                            MediaCodec.BUFFER_FLAG_END_OF_STREAM,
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
                        if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                            progressed = true
                            val outFmt = codec.outputFormat
                            if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                                sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                            }
                            if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                                channels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                            }
                        } else if (outIdx >= 0) {
                            progressed = true
                            if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                outputDone = true
                            }
                            val pts = bufferInfo.presentationTimeUs
                            val outBuf = codec.getOutputBuffer(outIdx)
                            if (outBuf != null && bufferInfo.size > 0 && pts >= startUs) {
                                outBuf.position(bufferInfo.offset)
                                outBuf.limit(bufferInfo.offset + bufferInfo.size)
                                val shortBuf = outBuf.order(ByteOrder.LITTLE_ENDIAN).asShortBuffer()
                                val totalShorts = shortBuf.remaining()
                                val ch = channels.coerceAtLeast(1)
                                val frameCount = totalShorts / ch
                                if (frameCount > 0) {
                                    val mono = FloatArray(frameCount)
                                    var f = 0
                                    while (f < frameCount) {
                                        var sum = 0f
                                        val base = f * ch
                                        for (c in 0 until ch) {
                                            sum += shortBuf.get(base + c).toFloat()
                                        }
                                        mono[f] = sum / ch
                                        f++
                                    }
                                    val step = sampleRate.toDouble() / targetRate
                                    outByteBuf.clear()
                                    while (resamplePhase < frameCount) {
                                        val idx0 = resamplePhase.toInt()
                                        val frac = (resamplePhase - idx0).toFloat()
                                        val s0 = mono[idx0]
                                        val s1 = if (idx0 + 1 < frameCount) mono[idx0 + 1] else s0
                                        val sample = (s0 + (s1 - s0) * frac)
                                            .toInt()
                                            .coerceIn(-32768, 32767)
                                            .toShort()
                                        if (outByteBuf.remaining() < 2) {
                                            val len = outByteBuf.position()
                                            fos.write(outByteBuf.array(), 0, len)
                                            totalWritten += len
                                            outByteBuf.clear()
                                        }
                                        outByteBuf.putShort(sample)
                                        resamplePhase += step
                                    }
                                    resamplePhase -= frameCount
                                    val len = outByteBuf.position()
                                    if (len > 0) {
                                        fos.write(outByteBuf.array(), 0, len)
                                        totalWritten += len
                                    }
                                }
                            }
                            codec.releaseOutputBuffer(outIdx, false)
                        }
                        if (progressed) {
                            emptyIterations = 0
                        } else {
                            emptyIterations++
                        }
                    }
                } finally {
                    try { codec?.stop() } catch (_: Throwable) {}
                    try { codec?.release() } catch (_: Throwable) {}
                }
            }
            return totalWritten > 0L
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
        try {
            setForeground(
                AdSkipBridge.createAnalysisForegroundInfo(
                    applicationContext,
                    "Analyzing podcast audio...",
                ),
            )
        } catch (_: Throwable) {
        }
        val episodeId = inputData.getString("episodeId") ?: return@withContext Result.failure()
        val feedUrl = inputData.getString("feedUrl") ?: ""
        val filePath = inputData.getString("filePath") ?: return@withContext Result.failure()
        val map = AdSkipBridge.analyzeAudioNative(filePath) ?: return@withContext Result.success()
        val json = JSONObject(map).toString()
        AdSkipBridge.savePendingResult(applicationContext, episodeId, feedUrl, filePath, json)
        Result.success()
    }
}

class ChargingPodcastSyncWorker(
    appContext: Context,
    workerParams: WorkerParameters,
) : CoroutineWorker(appContext, workerParams) {
    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        val pm = applicationContext.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = pm?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Janthina:ChargingAdAnalysis",
        )?.apply {
            setReferenceCounted(false)
            try { acquire(95 * 60_000L) } catch (_: Throwable) {}
        }
        AdSkipBridge.isChargingWorkerActive = true
        try {
            try {
                setForeground(
                    AdSkipBridge.createAnalysisForegroundInfo(
                        applicationContext,
                        "Syncing podcasts & checking for ads...",
                    ),
                )
            } catch (_: Throwable) {
            }
            AdSkipBridge.dispatchChargingSweep(applicationContext)
        } finally {
            AdSkipBridge.isChargingWorkerActive = false
            try {
                if (wakeLock?.isHeld == true) wakeLock.release()
            } catch (_: Throwable) {
            }
        }
        Result.success()
    }
}

class SmartDownloadWorker(
    appContext: Context,
    workerParams: WorkerParameters,
) : CoroutineWorker(appContext, workerParams) {
    override suspend fun doWork(): Result = withContext(Dispatchers.IO) {
        try {
            val notif = AdSkipBridge.buildSmartDownloadNotification(
                applicationContext,
                "Smart Downloads",
                "Refreshing downloads on Wi-Fi...",
            )
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ForegroundInfo(
                    AdSkipBridge.NOTIF_ID_SMART_DL,
                    notif,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                ForegroundInfo(AdSkipBridge.NOTIF_ID_SMART_DL, notif)
            }
            setForeground(info)
        } catch (_: Throwable) {
        }
        AdSkipBridge.dispatchSmartDownload(applicationContext)
        Result.success()
    }
}

class AdAnalysisForegroundService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    private fun ensureWakeLock() {
        val existing = wakeLock
        if (existing?.isHeld == true) return
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        wakeLock = pm.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "Janthina:ManualAdAnalysis",
        ).apply {
            setReferenceCounted(false)
            try { acquire(90 * 60_000L) } catch (_: Throwable) {}
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Throwable) {
        }
        wakeLock = null
    }

    override fun onDestroy() {
        AdSkipBridge.isForegroundServiceRunning = false
        releaseWakeLock()
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            AdSkipBridge.isForegroundServiceRunning = false
            releaseWakeLock()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }
        ensureWakeLock()
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Analyzing podcast ads"
        val body = intent?.getStringExtra(EXTRA_BODY) ?: ""
        val current = intent?.getIntExtra(EXTRA_CURRENT, 0) ?: 0
        val total = intent?.getIntExtra(EXTRA_TOTAL, 0) ?: 0
        val notif = AdSkipBridge.buildAnalysisNotification(this, title, body, current, total)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                AdSkipBridge.NOTIF_ID_ANALYSIS,
                notif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(AdSkipBridge.NOTIF_ID_ANALYSIS, notif)
        }
        AdSkipBridge.isForegroundServiceRunning = true
        return START_NOT_STICKY
    }

    companion object {
        const val ACTION_UPDATE = "app.janthina.player.AD_ANALYSIS_UPDATE"
        const val ACTION_STOP = "app.janthina.player.AD_ANALYSIS_STOP"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_CURRENT = "current"
        const val EXTRA_TOTAL = "total"
    }
}
