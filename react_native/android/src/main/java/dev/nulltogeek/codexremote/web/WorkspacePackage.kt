package dev.nulltogeek.codexremote.web

import com.facebook.react.ReactPackage
import com.facebook.react.bridge.*
import com.facebook.react.uimanager.ViewManager

class WorkspacePackage(private val activity: ReactWorkspaceActivity) : ReactPackage {
    override fun createViewManagers(reactContext: ReactApplicationContext): List<ViewManager<*, *>> = emptyList()
    override fun createNativeModules(reactContext: ReactApplicationContext): List<NativeModule> = listOf(WorkspaceModule(reactContext, activity))
}

class WorkspaceModule(context: ReactApplicationContext, private val activity: ReactWorkspaceActivity) : ReactContextBaseJavaModule(context) {
    override fun getName() = "CodexWorkspace"
    @ReactMethod
    fun dispatch(op: String, args: String, promise: Promise) {
        activity.runOnUiThread {
            if (activity.isDestroyed || activity.isFinishing) promise.reject("closed", "The workspace was closed.")
            else activity.dispatch(op, args, promise)
        }
    }
}
