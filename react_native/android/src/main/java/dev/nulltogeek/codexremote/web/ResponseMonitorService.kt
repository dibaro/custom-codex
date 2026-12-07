package dev.nulltogeek.codexremote.web

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.IBinder
import android.webkit.CookieManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import dev.nulltogeek.codexremote.config.ServerOrigin
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.net.URL
import java.net.URLEncoder
import javax.net.ssl.HttpsURLConnection

/** Reads small, authenticated response summaries while the app is in the background. */
class ResponseMonitorService : Service() {
    private val origin = ServerOrigin.parse(BuildConfig.CODEX_SERVER_ORIGIN).value()
    private val notifications by lazy { ResponseNotifications(this, origin) }
    private val worker = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var polling: Job? = null
    private var account: String? = null
    private var sound = "chime"
    private var soundEnabled = true

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_DISABLE) {
            notifications.request(false)
            finishMonitoring()
            return START_NOT_STICKY
        }

        val requestedAccount = intent?.getStringExtra(EXTRA_ACCOUNT).orEmpty()
        val requestedSound = intent?.getStringExtra(EXTRA_SOUND).orEmpty()
        val requestedSoundEnabled = intent?.getBooleanExtra(EXTRA_SOUND_ENABLED, true) ?: true
        if (!ResponseAlertPolicy.validToken(requestedAccount) ||
            !notifications.canMonitor(requestedSound, requestedSoundEnabled)) {
            finishMonitoring()
            return START_NOT_STICKY
        }
        try {
            startForeground(MONITOR_ID, monitoringNotification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } catch (_: RuntimeException) {
            finishMonitoring()
            return START_NOT_STICKY
        }

        sound = requestedSound
        soundEnabled = requestedSoundEnabled
        if (requestedAccount != account || polling?.isActive != true) {
            polling?.cancel()
            account = requestedAccount
            polling = worker.launch { watch(requestedAccount) }
        }
        return START_NOT_STICKY
    }

    private suspend fun watch(owner: String) {
        var cursor: String? = null
        var backoffMs = 2000L
        while (currentCoroutineContext().isActive && account == owner) {
            if (!notifications.canMonitor(sound, soundEnabled)) break
            val target = responseStatusUrl(origin, cursor)
            // The HttpOnly session cookie never passes through JavaScript, an Intent,
            // disk owned by this service, a redirect or a different endpoint.
            val cookie = try {
                responseStatusCookie(CookieManager.getInstance().getCookie(target))
            } catch (_: RuntimeException) { null }
            if (cookie == null) {
                notifications.cancelAlerts()
                break
            }
            try {
                val page = withContext(Dispatchers.IO) { fetchStatus(target, origin, cookie) }
                if (page.status in 401..403) {
                    notifications.cancelAlerts()
                    break
                }
                if (page.status == 404 || page.status == 501) break
                if (page.status == 409 && cursor != null) {
                    cursor = null
                    continue
                }
                if (page.status != 200 || page.body == null) throw IOException("Response status unavailable")
                val summary = JSONObject(page.body)
                if (summary.optString("accountId") != owner) {
                    notifications.cancelAlerts()
                    break
                }
                val nextCursor = summary.optString("cursor")
                if (!Regex("[0-9]{1,16}").matches(nextCursor)) throw IOException("Invalid response status cursor")
                if (cursor != null) {
                    for (completion in responseStatusCompletions(summary, owner, origin, sound, soundEnabled)) {
                        notifications.completeInBackground(completion)
                    }
                }
                cursor = nextCursor
                backoffMs = 2000L
                delay(5000L)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                delay(backoffMs)
                backoffMs = (backoffMs * 2).coerceAtMost(60_000L)
            }
        }
        if (account == owner) finishMonitoring()
    }

    private fun monitoringNotification(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(MONITOR_CHANNEL, "Background response alerts", NotificationManager.IMPORTANCE_LOW))
        val home = PendingIntent.getActivity(this, 0, Intent(this, ReactWorkspaceActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE)
        val disable = PendingIntent.getService(this, 0, Intent(this, ResponseMonitorService::class.java)
            .setAction(ACTION_DISABLE), PendingIntent.FLAG_IMMUTABLE)
        return NotificationCompat.Builder(this, MONITOR_CHANNEL)
            .setSmallIcon(R.drawable.ic_response_notification)
            .setContentTitle("Codex response alerts")
            .setContentText("Watching for finished responses")
            .setContentIntent(home)
            .setOngoing(true)
            .setSilent(true)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .addAction(0, "Turn off", disable)
            .build()
    }

    private fun finishMonitoring() {
        account = null
        polling?.cancel()
        polling = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onTimeout(startId: Int, fgsType: Int) {
        finishMonitoring()
    }

    override fun onDestroy() {
        account = null
        worker.cancel()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    companion object {
        private const val MONITOR_CHANNEL = "response_monitor"
        private const val MONITOR_ID = 404
        private const val ACTION_DISABLE = "dev.nulltogeek.codexremote.web.STOP_RESPONSE_MONITOR"
        private const val EXTRA_ACCOUNT = "response_monitor_account"
        private const val EXTRA_SOUND = "response_monitor_sound"
        private const val EXTRA_SOUND_ENABLED = "response_monitor_sound_enabled"

        internal fun start(context: Context, account: String, sound: String, soundEnabled: Boolean) {
            try {
                ContextCompat.startForegroundService(context, Intent(context, ResponseMonitorService::class.java)
                    .putExtra(EXTRA_ACCOUNT, account).putExtra(EXTRA_SOUND, sound).putExtra(EXTRA_SOUND_ENABLED, soundEnabled))
            } catch (_: RuntimeException) {
                // Android may reject a foreground-service start; try again on resume.
            }
        }

        internal fun stop(context: Context) {
            context.stopService(Intent(context, ResponseMonitorService::class.java))
        }
    }
}

internal fun responseStatusUrl(origin: String, cursor: String?): String =
    "$origin/v1/response-completions" + if (cursor == null) "" else "?after=" + URLEncoder.encode(cursor, "UTF-8")

private val sessionCookie = Regex("__Host-codex-session=[A-Za-z0-9_-]{43}")

internal fun responseStatusCookie(cookies: String?): String? =
    cookies?.split(';')?.map { it.trim() }?.filter { it.startsWith("__Host-codex-session=") }
        ?.singleOrNull()?.takeIf(sessionCookie::matches)

internal fun responseStatusCompletions(
    summary: JSONObject, account: String, origin: String, sound: String, soundEnabled: Boolean,
): List<ResponseAlert> {
    val completed = summary.optJSONArray("items") ?: return emptyList()
    return (0 until completed.length()).mapNotNull { index ->
        val item = completed.optJSONObject(index) ?: return@mapNotNull null
        val target = ResponseAlertTarget(item.optString("threadId"), origin, account)
        val turnId = item.optString("turnId")
        if (!ResponseAlertPolicy.validTarget(target, origin) || !ResponseAlertPolicy.validToken(turnId)) return@mapNotNull null
        ResponseAlert(target, turnId, item.optString("title").take(160), sound, soundEnabled)
    }
}

private data class ResponseStatusPage(val status: Int, val body: String?)

private fun fetchStatus(target: String, origin: String, cookie: String): ResponseStatusPage {
    val connection = URL(target).openConnection() as HttpsURLConnection
    try {
        connection.instanceFollowRedirects = false
        connection.useCaches = false
        connection.connectTimeout = 8000
        connection.readTimeout = 8000
        connection.setRequestProperty("Cookie", cookie)
        connection.setRequestProperty("Origin", origin)
        connection.setRequestProperty("Accept", "application/json")
        val code = connection.responseCode
        if (code != 200) return ResponseStatusPage(code, null)
        val bytes = connection.inputStream.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                if (output.size() + count > 256 * 1024) throw IOException("Response status is too large")
                output.write(buffer, 0, count)
            }
            output.toByteArray()
        }
        return ResponseStatusPage(code, bytes.toString(Charsets.UTF_8))
    } finally {
        connection.disconnect()
    }
}
