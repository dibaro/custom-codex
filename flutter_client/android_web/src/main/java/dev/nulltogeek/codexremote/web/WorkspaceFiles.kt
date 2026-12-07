package dev.nulltogeek.codexremote.web

import android.app.AlertDialog
import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.util.Base64
import android.webkit.WebView
import android.widget.Toast
import androidx.core.content.FileProvider
import kotlinx.coroutines.*
import org.json.JSONObject
import org.json.JSONTokener
import java.io.File
import java.util.UUID
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume

/** Exchanges bytes with the trusted top-level workspace. No storage permission or file path is exposed to JavaScript. */
class WorkspaceFiles(private val activity: Activity, private val web: WebView, state: Bundle?) {
    private val scope = MainScope()
    private val root = File(activity.cacheDir, "chat-files")
    private var request: String? = state?.getString("fileRequest")
    private var staged: File? = state?.getString("fileSavePath")?.let(::File)?.takeIf {
        it.parentFile?.parentFile == root && it.isFile
    }

    private var pdf: AlertDialog? = null
    private var awaitingDestination = staged != null

    init {
        if (staged == null) request = null
        scope.launch(Dispatchers.IO) {
            val cutoff = System.currentTimeMillis() - TimeUnit.DAYS.toMillis(1)
            root.listFiles()?.filter { it.lastModified() < cutoff && it != staged?.parentFile }
                ?.forEach { it.deleteRecursively() }
        }
    }

    private fun trusted() = web.url?.let { WorkspaceActivity.trustedOrigin(Uri.parse(it)) } == true

    private suspend fun js(expression: String): Any? {
        check(trusted()) { "The workspace was closed." }
        val value = suspendCancellableCoroutine<String> { continuation ->
            web.evaluateJavascript(expression) { if (continuation.isActive) continuation.resume(it ?: "null") }
        }
        return JSONTokener(value).nextValue()
    }

    fun start(id: String?) {
        if (id == null || !Regex("[0-9a-f]{36}").matches(id) || !trusted()) return
        if (request != null) {
            notifyPage(id, "Finish the current file action first.")
            return
        }
        request = id
        scope.launch {
            try {
                val meta = js("window.codexFileTransfer?.metadata('$id')") as? JSONObject
                    ?: error("Choose the file again.")
                val name = meta.getString("name").substringAfterLast('/').substringAfterLast('\\')
                    .filter { it.code >= 32 && it.code != 127 }.trim().take(180)
                val size = meta.getInt("size")
                require(name.isNotEmpty() && name != "." && name != "..") { "Invalid file." }
                require(size in 0..100 * 1024 * 1024) { "Chat downloads support files up to 100 MB." }
                val mime = meta.optString("mime").takeIf { Regex("[A-Za-z0-9.+-]+/[A-Za-z0-9.+-]+").matches(it) } ?: "application/octet-stream"
                val directory = File(root, UUID.randomUUID().toString())
                val file = File(directory, name)
                staged = file
                withContext(Dispatchers.IO) { check(directory.mkdirs()) }
                file.outputStream().use { out ->
                    var offset = 0
                    while (offset < size) {
                        val chunk = js("window.codexFileTransfer?.chunk('$id',$offset)") as? String
                            ?: error("File transfer was interrupted.")
                        val length = withContext(Dispatchers.IO) {
                            val data = Base64.decode(chunk, Base64.NO_WRAP)
                            require(data.size == minOf(49152, size - offset))
                            out.write(data)
                            data.size
                        }
                        offset += length
                    }
                }
                if (meta.getBoolean("preview") && mime == "application/pdf") {
                    pdf = previewPdf(activity, scope, file) { pdf = null; finish() }
                } else if (meta.getBoolean("preview")) {
                    val uri = FileProvider.getUriForFile(activity, activity.packageName + ".apkprovider", file)
                    val view = Intent(Intent.ACTION_VIEW).setDataAndType(uri, mime)
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    view.clipData = ClipData.newRawUri("Attachment", uri)
                    activity.startActivity(Intent.createChooser(view, "Open file"))
                    finish(keepPreview = true)
                } else {
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                        .setType(mime).putExtra(Intent.EXTRA_TITLE, name)
                    awaitingDestination = true
                    activity.startActivityForResult(intent, SAVE_FILE)
                }
            } catch (e: CancellationException) { throw e }
            catch (e: Exception) { finish(e.message ?: "Could not open this file.") }
        }
    }

    fun saveResult(result: Int, uri: Uri?) {
        awaitingDestination = false
        val file = staged
        if (result != Activity.RESULT_OK) { finish(); return }
        scope.launch {
            try {
                require(file != null && uri?.scheme == "content") { "Select a destination and try again." }
                withContext(Dispatchers.IO) {
                    val output = activity.contentResolver.openOutputStream(uri!!, "wt") ?: error("Could not write the file.")
                    output.use { out -> file.inputStream().use { input -> input.copyTo(out) } }
                }
                Toast.makeText(activity, "File saved", Toast.LENGTH_SHORT).show()
                finish()
            } catch (e: CancellationException) { throw e }
            catch (e: Exception) { finish(e.message ?: "Could not save this file.") }
        }
    }

    private fun notifyPage(id: String, error: String?) {
        if (trusted()) web.evaluateJavascript("window.codexFileTransfer?.finish('$id',${error?.let(JSONObject::quote) ?: "null"})", null)
    }

    private fun finish(error: String? = null, keepPreview: Boolean = false) {
        val id = request
        val directory = staged?.parentFile
        awaitingDestination = false
        staged = null
        request = null
        if (!keepPreview && directory != null) scope.launch(Dispatchers.IO) { directory.deleteRecursively() }
        if (id != null) notifyPage(id, error)
    }

    fun save(state: Bundle) {
        if (!awaitingDestination) return
        state.putString("fileRequest", request)
        state.putString("fileSavePath", staged?.absolutePath)
    }

    fun close() { pdf?.dismiss(); scope.cancel() }

    companion object { const val SAVE_FILE = 14 }
}
