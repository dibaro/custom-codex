package dev.nulltogeek.codexremote.web

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentResolver
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.view.KeyEvent
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import android.widget.Toast
import androidx.core.view.ContentInfoCompat
import androidx.core.view.ViewCompat
import android.provider.OpenableColumns
import android.webkit.*
import android.widget.FrameLayout
import com.facebook.hermes.reactexecutor.HermesExecutorFactory
import com.facebook.react.ReactInstanceManager
import com.facebook.react.ReactRootView
import com.facebook.react.bridge.Promise
import com.facebook.react.common.LifecycleState
import com.facebook.react.modules.core.DefaultHardwareBackBtnHandler
import com.facebook.react.modules.core.DeviceEventManagerModule
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap

/** React renders the workspace. An origin-bound document owns the existing cookies, IndexedDB and RPC connection. */
class ReactWorkspaceActivity : WorkspaceActivity(), DefaultHardwareBackBtnHandler {
    private lateinit var manager: ReactInstanceManager
    private lateinit var root: ReactRootView
    private var port: WebMessagePort? = null
    private var soundPlayer: MediaPlayer? = null
    private var latest: String? = null
    private val pending = mutableMapOf<Int, (JSONObject) -> Unit>()
    private val pasteGrants = mutableMapOf<Int, ContentInfoCompat>()
    private val documents = ConcurrentHashMap<String, Uri>()
    private var serial = 0
    private val origin = configuredServerOrigin()
    private val engine = "$origin/mobile/session.html"

    override fun startWorkspace() {
        manager = ReactInstanceManager.builder().setApplication(application)
            .setCurrentActivity(this).setBundleAssetName("index.android.bundle")
            .setJavaScriptExecutorFactory(HermesExecutorFactory())
            .addPackage(WorkspaceUiPackage()).addPackage(WorkspacePackage(this))
            .setUseDeveloperSupport(false).setInitialLifecycleState(LifecycleState.BEFORE_RESUME).build()
        root = ReactRootView(this)
        web.importantForAccessibility = android.view.View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        frame.addView(web, FrameLayout.LayoutParams(1, 1))
        frame.addView(root)
        root.viewTreeObserver.addOnGlobalFocusChangeListener { _, field ->
            if (field is EditText && field.getTag(com.facebook.react.R.id.view_tag_native_id) == "chat-composer") {
                field.setOnKeyListener { _, code, event ->
                    val enter = code == KeyEvent.KEYCODE_ENTER || code == KeyEvent.KEYCODE_NUMPAD_ENTER
                    if (!enter || event.isAltPressed || event.isMetaPressed) return@setOnKeyListener false
                    if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
                        if (event.isCtrlPressed || event.isShiftPressed) {
                            val start = field.selectionStart
                            val end = field.selectionEnd
                            if (start >= 0 && end >= 0) {
                                field.text.replace(minOf(start, end), maxOf(start, end), "\n")
                                field.setSelection(minOf(start, end) + 1)
                            }
                        } else {
                            field.onEditorAction(EditorInfo.IME_ACTION_SEND)
                        }
                    }
                    true
                }
                ViewCompat.setOnReceiveContentListener(field, arrayOf("image/*")) { _, payload ->
                    val parts = payload.partition { imageUri(it) != null }
                    parts.first?.let { pasteContent(it) }
                    parts.second
                }
            }
        }
        root.startReactApplication(manager, "CustomCodex", null)
        web.loadUrl(engine)
    }

    override fun allowNavigation(uri: Uri) = false

    override fun workspaceResource(request: WebResourceRequest): WebResourceResponse? {
        val uri = request.url
        if (!trustedOrigin(uri) || request.method != "GET") return null
        val path = uri.path ?: return null
        if (path.startsWith("/mobile/picked/")) {
            val file = documents.remove(path) ?: return WebResourceResponse("text/plain", "utf-8", null)
            return try {
                val stream = contentResolver.openInputStream(file) ?: throw java.io.IOException()
                WebResourceResponse(contentResolver.getType(file) ?: "application/octet-stream", null, stream)
            } catch (_: Exception) {
                WebResourceResponse("text/plain", "utf-8", 404, "File unavailable", emptyMap(), null)
            }
        }
        val asset = when (path) {
            "/mobile/session.html" -> "session.html"
            "/mobile/session.js" -> "session.js"
            "/mobile/runtime.js" -> "runtime.js"
            "/mobile/file_actions.js" -> "file_actions.js"
            else -> return null
        }
        val content = if (asset == "session.html") {
            assets.open(asset).bufferedReader(Charsets.UTF_8).use {
                configuredSessionDocument(it.readText()).byteInputStream(Charsets.UTF_8)
            }
        } else assets.open(asset)
        return WebResourceResponse(if (asset.endsWith(".js")) "application/javascript" else "text/html", "utf-8", content)
    }

    override fun pageReady(url: String) {
        if (url != engine || isDestroyed) return
        val channel = web.createWebMessageChannel()
        port?.close()
        port = channel[0]
        channel[0].setWebMessageCallback(object : WebMessagePort.WebMessageCallback() {
            override fun onMessage(port: WebMessagePort, message: WebMessage) {
                val data = JSONObject(message.data ?: return)
                if (data.has("sound")) {
                    playNotificationSound(data.getString("sound"))
                } else if (data.has("state")) {
                    latest = data.getString("state")
                    manager.currentReactContext?.getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
                        ?.emit("workspaceState", latest)
                } else {
                    pending.remove(data.optInt("id"))?.invoke(data)
                }
            }
        })
        // Android creates a message with an opaque sender origin. Bind the port to this
        // locally packaged document with a one-time challenge and an exact target origin.
        val handshake = UUID.randomUUID().toString()
        web.evaluateJavascript("window.workspaceHandshake = " + JSONObject.quote(handshake)) {
            if (!isDestroyed && web.url == engine) {
                web.postWebMessage(WebMessage(handshake, arrayOf(channel[1])), Uri.parse(origin))
            }
        }
    }

    private fun playNotificationSound(name: String) {
        val resource = when (name) {
            "chime" -> R.raw.chime
            "bell" -> R.raw.bell
            "ripple" -> R.raw.ripple
            "marimba" -> R.raw.marimba
            "spark" -> R.raw.spark
            else -> return
        }
        val audio = getSystemService(AudioManager::class.java)
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        soundPlayer?.release()
        soundPlayer = null
        val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        val player = MediaPlayer.create(this, resource, attributes, AudioManager.AUDIO_SESSION_ID_GENERATE) ?: return
        soundPlayer = player
        fun release() {
            if (soundPlayer === player) {
                soundPlayer = null
                player.release()
            }
        }
        player.setOnCompletionListener { release() }
        player.setOnErrorListener { _, _, _ -> release(); true }
        try { player.start() } catch (_: IllegalStateException) { release() }
    }

    fun dispatch(op: String, args: String, promise: Promise) {
        if (op == "snapshot") { promise.resolve(latest); return }
        if (op == "checkUpdate") { updater.check(true); promise.resolve(null); return }
        val active = port
        if (active == null || web.url != engine) { promise.reject("closed", "Reconnect to the workspace."); return }
        val params = JSONObject(args)
        val finish: (JSONObject) -> Unit = { reply ->
            if (reply.has("error")) promise.reject("workspace", reply.getString("error"))
            else promise.resolve(reply.optString("result", "null"))
        }
        if (op != "pick") { send(active, op, params, finish); return }
        val source = params.getString("source")
        if (source == "clipboard") {
            try {
                val clipboard = getSystemService(ClipboardManager::class.java)
                val images = imageUris(clipboard.primaryClip)
                require(images.isNotEmpty()) { "Copy an image, then paste it into the message box." }
                sendFiles(images, params, true, null, finish)
            } catch (e: Exception) { promise.reject("clipboard", e) }
        } else chooseFiles(source) { selection ->
            sendFiles(selection.orEmpty().toList(), params, false, null, finish)
        }
    }

    private fun imageUri(item: ClipData.Item): Uri? {
        val uri = item.uri ?: return null
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
        return try { uri.takeIf { contentResolver.getType(it)?.startsWith("image/") == true } }
        catch (_: SecurityException) { null }
    }

    private fun imageUris(clip: ClipData?): List<Uri> =
        if (clip == null) emptyList() else (0 until clip.itemCount).mapNotNull { imageUri(clip.getItemAt(it)) }

    private fun pasteContent(content: ContentInfoCompat) {
        val state = latest?.let { JSONObject(it) } ?: return
        if (!state.optBoolean("signedIn")) return
        val params = JSONObject()
            .put("_account", if (state.isNull("accountId")) state.optString("username") else state.get("accountId"))
            .put("_thread", state.optJSONObject("selected")?.optString("id") ?: "")
            .put("projectId", state.opt("projectId") ?: JSONObject.NULL)
        sendFiles(imageUris(content.clip), params, true, content) { result ->
            if (result.has("error") && !isDestroyed)
                Toast.makeText(this, result.getString("error"), Toast.LENGTH_LONG).show()
        }
    }

    private fun sendFiles(files: List<Uri>, params: JSONObject, pasted: Boolean, grant: ContentInfoCompat?,
                          finish: (JSONObject) -> Unit) {
        val paths = mutableListOf<String>()
        try {
            val active = port ?: error("Reconnect to the workspace.")
            check(web.url == engine) { "Reconnect to the workspace." }
            val descriptors = JSONArray()
            for (uri in files) {
                val mime = contentResolver.getType(uri) ?: "application/octet-stream"
                var name = if (pasted) "Pasted image." + mime.substringAfter('/').substringBefore('+') else "Attachment"
                var size = -1L
                contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use {
                    if (it.moveToFirst()) {
                        val nameColumn = it.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        val sizeColumn = it.getColumnIndex(OpenableColumns.SIZE)
                        if (nameColumn >= 0 && !it.isNull(nameColumn)) name = it.getString(nameColumn)
                        if (sizeColumn >= 0 && !it.isNull(sizeColumn)) size = it.getLong(sizeColumn)
                    }
                }
                val path = "/mobile/picked/" + UUID.randomUUID()
                paths.add(path)
                documents[path] = uri
                descriptors.put(JSONObject().put("url", path).put("name", name).put("size", size).put("mime", mime))
            }
            params.put("files", descriptors)
            val id = send(active, "pickedFiles", params) { result ->
                paths.forEach { documents.remove(it) }
                finish(result)
            }
            if (grant != null) pasteGrants[id] = grant
        } catch (e: Exception) {
            paths.forEach { documents.remove(it) }
            finish(JSONObject().put("error", e.message ?: "Could not read the attachment."))
        }
    }

    private fun send(active: WebMessagePort, op: String, params: JSONObject, finish: (JSONObject) -> Unit): Int {
        val id = ++serial
        active.postMessage(WebMessage(JSONObject().put("id", id).put("op", op).put("params", params).toString()))
        pending[id] = { reply -> pasteGrants.remove(id); finish(reply) }
        return id
    }

    override fun onResume() { super.onResume(); manager.onHostResume(this, this) }
    override fun onPause() { manager.onHostPause(this); super.onPause() }
    @Deprecated("Android back callback")
    override fun onBackPressed() { manager.onBackPressed() }
    override fun invokeDefaultOnBackPressed() { super.onBackPressed() }
    override fun onDestroy() {
        soundPlayer?.release()
        soundPlayer = null
        port?.close()
        pending.values.forEach { it(JSONObject().put("error", "The workspace was closed.")) }
        pasteGrants.clear()
        documents.clear()
        pending.clear()
        root.unmountReactApplication()
        manager.onHostDestroy(this)
        manager.destroy()
        super.onDestroy()
    }
}
