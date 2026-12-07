package dev.nulltogeek.codexremote.web

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationChannelGroup
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.ActivityNotFoundException
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.util.UUID

/** Shared notification channels and completion receipts for the Activity and monitor. */
internal class ResponseNotifications(private val context: Context, private val origin: String) {
    private val preferences = context.getSharedPreferences("response_notifications", Context.MODE_PRIVATE)
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private var lastScope: Pair<String, String>? = null
    private var scopeObserved = false
    init { createChannels() }

    val requested: Boolean get() = preferences.getBoolean("enabled", false)

    fun request(enabled: Boolean) {
        preferences.edit().putBoolean("enabled", enabled).apply()
        if (!enabled) cancelAlerts()
    }

    fun permissionRequested() { preferences.edit().putBoolean("permission_asked", true).apply() }

    fun permissionGranted(): Boolean = Build.VERSION.SDK_INT < 33 ||
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    fun canPrompt(): Boolean {
        val activity = context as? Activity ?: return false
        return Build.VERSION.SDK_INT >= 33 && !permissionGranted() &&
            (!preferences.getBoolean("permission_asked", false) ||
                activity.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))
    }

    fun canMonitor(sound: String, soundEnabled: Boolean): Boolean =
        requested && canPost(sound, soundEnabled)

    private fun canPost(sound: String, soundEnabled: Boolean): Boolean {
        val importance = notifications.getNotificationChannel(ResponseAlertPolicy.channelId(sound, soundEnabled))?.importance
            ?: NotificationManager.IMPORTANCE_NONE
        return permissionGranted() && notifications.areNotificationsEnabled() && importance != NotificationManager.IMPORTANCE_NONE
    }

    fun status(sound: String = "chime", soundEnabled: Boolean = true): JSONObject {
        val importance = notifications.getNotificationChannel(ResponseAlertPolicy.channelId(sound, soundEnabled))?.importance
            ?: NotificationManager.IMPORTANCE_NONE
        val appAllowed = notifications.areNotificationsEnabled()
        return JSONObject().put("supported", true).put("requested", requested)
            .put("permissionGranted", permissionGranted()).put("canPrompt", canPrompt())
            .put("enabled", canMonitor(sound, soundEnabled))
            .put("channelBlocked", !appAllowed || importance < NotificationManager.IMPORTANCE_HIGH)
            .put("headsUpAllowed", appAllowed && importance >= NotificationManager.IMPORTANCE_HIGH)
    }

    fun updateState(state: JSONObject) {
        if (state.optBoolean("starting")) return
        val scope = stateScope(state)?.takeIf { it.first == origin }
        if (scopeObserved && scope == lastScope) return
        lastScope = scope
        scopeObserved = true
        val next = scope?.let { scopeKey(it.first, it.second) }
        val previous = preferences.getString("alert_scope", null)
        if (previous == next && preferences.getBoolean("alert_scope_initialized", false)) return
        cancelAlerts()
        preferences.edit().putBoolean("alert_scope_initialized", true).putString("alert_scope", next).apply()
    }

    /** The caller plays manual audio only for SOUND; notification-channel audio owns POPUP. */
    fun complete(payload: JSONObject, state: JSONObject?): ResponseAlertRoute {
        val target = ResponseAlertTarget(payload.optString("threadId"), payload.optString("origin"), payload.optString("account"))
        val alert = ResponseAlert(target, payload.optString("turnId"), payload.optString("title").take(160),
            payload.optString("sound").takeIf { it in ResponseAlertPolicy.sounds } ?: "chime", payload.optBoolean("soundEnabled", true))
        val scope = state?.let { stateScope(it) }
        val valid = ResponseAlertPolicy.validTarget(target, origin) && ResponseAlertPolicy.validToken(alert.turnId) &&
            scope != null && ResponseAlertPolicy.matches(target, scope.first, scope.second)
        if (!valid) return ResponseAlertRoute.IGNORE
        return deliver(alert, allowManualSound = true)
    }

    fun completeInBackground(alert: ResponseAlert) {
        if (!ResponseAlertPolicy.validTarget(alert.target, origin) ||
            !ResponseAlertPolicy.validToken(alert.turnId) ||
            scopeKey(alert.target.origin, alert.target.account) != preferences.getString("alert_scope", null) ||
            !canMonitor(alert.sound, alert.soundEnabled)) return
        deliver(alert, allowManualSound = false)
    }

    private fun deliver(alert: ResponseAlert, allowManualSound: Boolean): ResponseAlertRoute {
        val fresh = synchronized(receiptLock) {
            // Both the Activity and service consult the same current set before posting.
            val ledger = ResponseAlertLedger(preferences.getString("seen", "").orEmpty().split('\n'))
            ledger.claim(alert.key) && preferences.edit().putString("seen", ledger.snapshot().joinToString("\n")).commit()
        }
        val useManualSound = allowManualSound && alert.soundEnabled
        val route = ResponseAlertPolicy.route(true, fresh, requested, canPost(alert.sound, alert.soundEnabled), useManualSound)
        if (route != ResponseAlertRoute.POPUP) return route
        return if (post(alert.key, alert.target, "Codex response ready", alert.title.ifBlank { "Open Codex to read the response" }, alert.sound, alert.soundEnabled)) {
            ResponseAlertRoute.POPUP
        } else if (useManualSound) ResponseAlertRoute.SOUND else ResponseAlertRoute.SILENT
    }

    fun preview(state: JSONObject?): Boolean {
        val scope = state?.let { stateScope(it) } ?: return false
        if (scope.first != origin) return false
        val sound = state.optString("responseSound", "chime").takeIf { it in ResponseAlertPolicy.sounds } ?: "chime"
        val soundEnabled = state.optBoolean("soundEnabled", true)
        if (!status(sound, soundEnabled).optBoolean("enabled")) return false
        val selected = state.optJSONObject("selected")?.optString("id").orEmpty()
        val target = ResponseAlertTarget(selected, scope.first, scope.second).takeIf { ResponseAlertPolicy.validTarget(it, origin) }
        return post("preview-" + UUID.randomUUID(), target, "Codex notification test", "Response pop-ups are enabled", sound, soundEnabled)
    }

    fun openSettings(sound: String = "chime", soundEnabled: Boolean = true) {
        val activity = context as? Activity ?: return
        val intent = if (notifications.areNotificationsEnabled()) Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
            .putExtra(Settings.EXTRA_CHANNEL_ID, ResponseAlertPolicy.channelId(sound, soundEnabled))
        else Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        try { activity.startActivity(intent) }
        catch (_: ActivityNotFoundException) {
            activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + activity.packageName)))
        }
    }

    @SuppressLint("MissingPermission")
    private fun post(key: String, target: ResponseAlertTarget?, title: String, text: String, sound: String, soundEnabled: Boolean): Boolean {
        if (!permissionGranted()) return false
        val notification = buildNotification(key, target, title, text, sound, soundEnabled)
        return try { notifications.notify(TAG_PREFIX + key, NOTIFICATION_ID, notification); true }
        catch (_: RuntimeException) { false }
    }

    internal fun buildNotification(key: String, target: ResponseAlertTarget?, title: String, text: String,
                                   sound: String, soundEnabled: Boolean): android.app.Notification {
        val intent = targetIntent(context, target, key)
        val tap = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val public = NotificationCompat.Builder(context, ResponseAlertPolicy.channelId(sound, soundEnabled))
            .setSmallIcon(R.drawable.ic_response_notification).setContentTitle("Codex response ready")
            .setContentText("Open Codex to read the response").build()
        return NotificationCompat.Builder(context, ResponseAlertPolicy.channelId(sound, soundEnabled))
            .setSmallIcon(R.drawable.ic_response_notification).setContentTitle(title).setContentText(text)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE).setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE).setPublicVersion(public)
            .setContentIntent(tap).setAutoCancel(true).setOnlyAlertOnce(true).build()
    }

    fun cancelAlerts() {
        try {
            notifications.activeNotifications.filter { it.tag?.startsWith(TAG_PREFIX) == true }
                .forEach { notifications.cancel(it.tag, it.id) }
        } catch (_: RuntimeException) { /* Keep login/sign-out usable if Android's service is unavailable. */ }
    }

    private fun createChannels() {
        notifications.createNotificationChannelGroup(NotificationChannelGroup(CHANNEL_GROUP, "Response pop-ups"))
        val audio = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        for (sound in ResponseAlertPolicy.sounds + "silent") {
            val audible = sound != "silent"
            val channel = NotificationChannel(ResponseAlertPolicy.channelId(sound, audible),
                "Responses · " + sound.replaceFirstChar { it.uppercase() }, NotificationManager.IMPORTANCE_HIGH)
            channel.group = CHANNEL_GROUP
            channel.description = "Pop-up alerts when a response finishes in the connected Codex session"
            // Named resources remain valid when numeric resource IDs change on upgrade.
            channel.setSound(if (audible) Uri.parse("android.resource://${context.packageName}/raw/$sound") else null, if (audible) audio else null)
            channel.enableVibration(false)
            notifications.createNotificationChannel(channel)
        }
    }

    companion object {
        const val ACTION_OPEN = "dev.nulltogeek.codexremote.web.OPEN_RESPONSE"
        const val EXTRA_THREAD = "response_thread"
        const val EXTRA_ORIGIN = "response_origin"
        const val EXTRA_ACCOUNT = "response_account"
        private const val CHANNEL_GROUP = "response_popups"
        private const val TAG_PREFIX = "codex_response:"
        private const val NOTIFICATION_ID = 403
        private val receiptLock = Any()

        private fun scopeKey(origin: String, account: String) = ResponseAlertPolicy.digest(listOf(origin, account))

        fun stateScope(state: JSONObject): Pair<String, String>? {
            if (!state.optBoolean("signedIn")) return null
            val origin = state.optString("serverOrigin")
            val account = if (state.isNull("accountId")) state.optString("username") else state.optString("accountId")
            return if (origin.isNotBlank() && ResponseAlertPolicy.validToken(account)) origin to account else null
        }

        fun targetIntent(context: Context, target: ResponseAlertTarget?, key: String): Intent =
            Intent(context, ReactWorkspaceActivity::class.java)
                .setAction(ACTION_OPEN).setData(Uri.parse("codex-response://alert/" + key))
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .apply { if (target != null) putExtra(EXTRA_THREAD, target.threadId).putExtra(EXTRA_ORIGIN, target.origin).putExtra(EXTRA_ACCOUNT, target.account) }

        fun targetFrom(intent: Intent?, configuredOrigin: String): ResponseAlertTarget? {
            if (intent?.action != ACTION_OPEN) return null
            val target = ResponseAlertTarget(intent.getStringExtra(EXTRA_THREAD).orEmpty(),
                intent.getStringExtra(EXTRA_ORIGIN).orEmpty(), intent.getStringExtra(EXTRA_ACCOUNT).orEmpty())
            return target.takeIf { ResponseAlertPolicy.validTarget(it, configuredOrigin) }
        }
    }
}
