package dev.nulltogeek.codexremote.web

import android.animation.ObjectAnimator
import android.animation.PropertyValuesHolder
import android.animation.ValueAnimator
import android.view.View
import androidx.core.view.doOnAttach
import androidx.core.view.doOnDetach
import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.widget.ProgressBar
import android.widget.TextView
import android.text.format.Formatter
import dev.nulltogeek.codexremote.AppUpdate
import dev.nulltogeek.codexremote.apkInstallerIntent
import dev.nulltogeek.codexremote.parseAppUpdate
import dev.nulltogeek.codexremote.receiveAppUpdate
import dev.nulltogeek.codexremote.verifyUpdateApk
import dev.nulltogeek.codexremote.config.ServerOrigin
import kotlinx.coroutines.*
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.TimeUnit

/** Android owns the version comparison, download verification and installer handoff. */
class WebApkUpdater @JvmOverloads constructor(
    private val activity: Activity,
    saved: Bundle?,
    private val openConnection: (URL) -> HttpURLConnection = { it.openConnection() as HttpURLConnection }
) {
    private val server = ServerOrigin.parse(BuildConfig.CODEX_SERVER_ORIGIN)
    private val scope = MainScope()
    private val prefs = activity.getSharedPreferences("apk_updates", Activity.MODE_PRIVATE)
    private val cache = File(activity.cacheDir, "apk-updates")
    private val installed = activity.packageManager.getPackageInfo(activity.packageName, 0)
    private var work: Job? = null
    private var poll: Job? = null
    private var checking = false
    private var checkingDialog: AlertDialog? = null
    private var manual = false
    private var foreground = false
    private var nextAttempt = 0L
    private var dialog: AlertDialog? = null
    private var waitingForPermission: String? = saved?.getString("apkUpdatePermission")

    private var readyUpdate: String? = saved?.getString("apkUpdateReady")

    val version: String get() = installed.versionName.orEmpty()

    fun resume() {
        foreground = true
        poll?.cancel()
        poll = scope.launch {
            while (isActive) {
                val now = System.currentTimeMillis()
                if (waitingForPermission == null && readyUpdate == null && dialog?.isShowing != true &&
                    now - prefs.getLong("lastCheck", 0) !in 0 until TimeUnit.MINUTES.toMillis(1) &&
                    now >= nextAttempt) check(false)
                delay(TimeUnit.MINUTES.toMillis(5))
            }
        }
        if (waitingForPermission == null && dialog?.isShowing != true) readyUpdate?.let { showReady(it) }
    }

    fun pause() { foreground = false; poll?.cancel() }
    fun save(state: Bundle) {
        state.putString("apkUpdatePermission", waitingForPermission)
        state.putString("apkUpdateReady", readyUpdate)
    }
    fun close() { scope.cancel(); dialog?.dismiss() }

    private fun progressView(): View {
        val view = activity.layoutInflater.inflate(R.layout.update_download, null)
        view.findViewById<View>(R.id.update_logo).doOnAttach { logo ->
            if (ValueAnimator.areAnimatorsEnabled()) {
                val pulse = ObjectAnimator.ofPropertyValuesHolder(logo,
                    PropertyValuesHolder.ofFloat(View.SCALE_X, 1f, 0.88f),
                    PropertyValuesHolder.ofFloat(View.SCALE_Y, 1f, 0.88f)
                ).apply {
                    duration = 550
                    repeatMode = ValueAnimator.REVERSE
                    repeatCount = ValueAnimator.INFINITE
                    start()
                }
                logo.doOnDetach { pulse.cancel() }
            }
        }
        return view
    }

    fun check(requested: Boolean) {
        if (work?.isActive == true && !checking) return
        manual = manual || requested
        if (requested && foreground && checkingDialog?.isShowing != true) {
            val view = progressView()
            view.findViewById<ProgressBar>(R.id.update_progress).isIndeterminate = true
            view.findViewById<TextView>(R.id.update_status).setText(R.string.checking_update)
            show(AlertDialog.Builder(activity).setTitle("App updates").setView(view)
                .setOnCancelListener { manual = false; work?.cancel() }
                .setNegativeButton("Cancel") { _, _ -> manual = false; work?.cancel() })
            checkingDialog = dialog
        }
        if (checking) return
        checking = true
        nextAttempt = System.currentTimeMillis() + TimeUnit.MINUTES.toMillis(1)
        work = scope.launch(start = CoroutineStart.UNDISPATCHED) {
            try {
                val raw = withContext(Dispatchers.IO) {
                    fetch("web.json") { connection ->
                        connection.inputStream.use {
                            val out = java.io.ByteArrayOutputStream()
                            val buffer = ByteArray(4096)
                            while (true) {
                                val count = it.read(buffer)
                                if (count < 0) break
                                require(out.size() + count <= 65536) { "Invalid update information" }
                                out.write(buffer, 0, count)
                            }
                            out.toString("UTF-8")
                        }
                    }
                }
                val update = parse(raw)
                if (!foreground) return@launch
                prefs.edit().putLong("lastCheck", System.currentTimeMillis()).apply()
                if (update.versionCode > installed.longVersionCode) {
                    if (!manual && prefs.getLong("deferredVersion", 0) == update.versionCode &&
                        prefs.getLong("deferredUntil", 0) > System.currentTimeMillis()) return@launch
                    fun later() {
                        prefs.edit().putLong("deferredVersion", update.versionCode)
                            .putLong("deferredUntil", System.currentTimeMillis() + TimeUnit.DAYS.toMillis(1)).apply()
                    }
                    show(AlertDialog.Builder(activity).setTitle("Update available · ${update.versionName}")
                        .setMessage("Installed: $version\n\n${update.notes}")
                        .setOnCancelListener { later() }
                        .setNegativeButton("Later") { _, _ -> later() }
                        .setPositiveButton("Download update") { _, _ -> download(raw, update) })
                } else if (manual) {
                    message("App updates", "Codex $version is up to date.")
                }
            } catch (e: Exception) {
                if (e is CancellationException) throw e
                if (foreground && manual) message("Couldn’t check for updates", e.message ?: "Check WireGuard and try again.")
            } finally {
                checkingDialog?.dismiss()
                checkingDialog = null
                checking = false
                manual = false
            }
        }
    }

    private fun parse(raw: String) = parseAppUpdate(Json.parseToJsonElement(raw).jsonObject, activity.packageName, Build.VERSION.SDK_INT)

    private fun download(raw: String, update: AppUpdate) {
        val size = Formatter.formatShortFileSize(activity, update.size)
        val view = progressView()
        val bar = view.findViewById<ProgressBar>(R.id.update_progress)
        val status = view.findViewById<TextView>(R.id.update_status)
        fun report(percent: Int) {
            bar.isIndeterminate = false
            bar.progress = percent
            status.text = activity.getString(R.string.update_percent, percent, size)
        }
        fun verifying() {
            bar.isIndeterminate = true
            status.setText(R.string.verifying_update)
        }
        report(0)
        show(AlertDialog.Builder(activity).setTitle("Downloading update").setView(view)
            .setCancelable(false).setNegativeButton("Cancel") { _, _ -> work?.cancel() })
        work = scope.launch {
            try {
                withContext(Dispatchers.IO) {
                    val file = File(cache, update.sha256 + ".apk")
                    if (file.isFile) {
                        withContext(Dispatchers.Main) { verifying() }
                        if (runCatching { verifyUpdateApk(activity, file, update) }.isSuccess) return@withContext
                        withContext(Dispatchers.Main) { report(0) }
                    }
                    val connection = connect(update.sha256 + ".apk")
                    try {
                        connection.inputStream.use { input ->
                            receiveAppUpdate(input, cache, update) { percent ->
                                activity.runOnUiThread { report(percent) }
                            }
                        }
                    } finally { connection.disconnect() }
                    withContext(Dispatchers.Main) { verifying() }
                    verifyUpdateApk(activity, file, update)
                }
                dialog?.dismiss()
                readyUpdate = raw
                if (foreground) showReady(raw)
            } catch (e: Exception) {
                if (e is CancellationException) throw e
                if (foreground) message("Download failed", e.message ?: "Try again.")
                else dialog?.dismiss()
            }
        }
    }

    private fun showReady(raw: String) {
        val update = parse(raw)
        if (update.versionCode <= installed.longVersionCode) {
            readyUpdate = null
            return
        }
        show(AlertDialog.Builder(activity).setTitle("Update ready")
            .setMessage("Install Codex ${update.versionName}?")
            .setOnCancelListener { readyUpdate = null }
            .setNegativeButton("Later") { _, _ -> readyUpdate = null }
            .setPositiveButton("Install update") { _, _ ->
                readyUpdate = null
                install(raw)
            })
    }

    private fun install(raw: String) {
        work = scope.launch {
            try {
                val update = parse(raw)
                require(update.versionCode > installed.longVersionCode) { "This version is already installed." }
                val file = File(cache, update.sha256 + ".apk")
                withContext(Dispatchers.IO) { verifyUpdateApk(activity, file, update) }
                if (!foreground) return@launch
                if (!activity.packageManager.canRequestPackageInstalls()) {
                    waitingForPermission = raw
                    activity.startActivityForResult(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:" + activity.packageName)), PERMISSION_REQUEST)
                } else activity.startActivity(apkInstallerIntent(activity, file))
            } catch (e: Exception) {
                if (e is CancellationException) throw e
                waitingForPermission = null
                if (foreground) message("Couldn’t install update", e.message ?: "Try again.")
            }
        }
    }

    // Activity results arrive before onResume. Defer the handoff until the activity is visible.
    fun permissionReturned() {
        val raw = waitingForPermission ?: return
        waitingForPermission = null
        activity.window.decorView.post {
            if (activity.isFinishing || activity.isDestroyed) return@post
            if (activity.packageManager.canRequestPackageInstalls()) install(raw)
            else message("Installation permission needed", "Allow installs from Codex to install this update.")
        }
    }

    private fun message(title: String, text: String) = show(AlertDialog.Builder(activity)
        .setTitle(title).setMessage(text).setPositiveButton("OK", null))

    private fun show(builder: AlertDialog.Builder) {
        dialog?.dismiss()
        dialog = builder.show()
    }

    private fun connect(filename: String): HttpURLConnection {
        val connection = openConnection(URL(server.downloadUrl(filename)))
        connection.instanceFollowRedirects = false
        connection.useCaches = false
        connection.connectTimeout = 10000
        connection.readTimeout = 30000
        try {
            check(connection.responseCode == 200) { "Update server returned HTTP ${connection.responseCode}. Check your WireGuard connection." }
            return connection
        } catch (e: Exception) { connection.disconnect(); throw e }
    }

    private inline fun <T> fetch(filename: String, read: (HttpURLConnection) -> T): T {
        val connection = connect(filename)
        return try { read(connection) } finally { connection.disconnect() }
    }

    companion object { const val PERMISSION_REQUEST = 11 }
}
