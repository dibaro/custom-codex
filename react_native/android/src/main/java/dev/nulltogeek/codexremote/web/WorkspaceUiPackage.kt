package dev.nulltogeek.codexremote.web

import android.graphics.Rect
import android.view.View
import android.view.accessibility.AccessibilityManager
import com.facebook.react.BaseReactPackage
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.shell.MainReactPackage
import com.facebook.react.uimanager.ThemedReactContext
import com.facebook.react.uimanager.ViewManager
import com.facebook.react.views.scroll.ReactHorizontalScrollView
import com.facebook.react.views.scroll.ReactHorizontalScrollViewManager
import com.facebook.react.views.scroll.ReactScrollView
import com.facebook.react.views.scroll.ReactScrollViewManager

// Touch focus and layout passes can ask ScrollView to reveal an entire message.
// Keep explicit keyboard and accessibility navigation available.
private fun View.keepTouchScrollPosition() = isInTouchMode &&
    context.getSystemService(AccessibilityManager::class.java)?.isTouchExplorationEnabled != true

private class VerticalScrollManager : ReactScrollViewManager() {
    override fun createViewInstance(context: ThemedReactContext): ReactScrollView =
        object : ReactScrollView(context) {
            override fun computeScrollDeltaToGetChildRectOnScreen(rect: Rect): Int =
                if (keepTouchScrollPosition()) 0 else super.computeScrollDeltaToGetChildRectOnScreen(rect)
        }
}

private class HorizontalScrollManager : ReactHorizontalScrollViewManager() {
    override fun createViewInstance(context: ThemedReactContext): ReactHorizontalScrollView =
        object : ReactHorizontalScrollView(context) {
            override fun computeScrollDeltaToGetChildRectOnScreen(rect: Rect): Int =
                if (keepTouchScrollPosition()) 0 else super.computeScrollDeltaToGetChildRectOnScreen(rect)
        }
}

internal class WorkspaceUiPackage : BaseReactPackage() {
    private val standard = MainReactPackage()
    override fun getModule(name: String, reactContext: ReactApplicationContext) = standard.getModule(name, reactContext)
    override fun getReactModuleInfoProvider() = standard.getReactModuleInfoProvider()
    override fun createViewManagers(reactContext: ReactApplicationContext): List<ViewManager<*, *>> =
        standard.createViewManagers(reactContext).map { manager ->
            when (manager) {
                is ReactScrollViewManager -> VerticalScrollManager()
                is ReactHorizontalScrollViewManager -> HorizontalScrollManager()
                else -> manager
            }
        }
}
