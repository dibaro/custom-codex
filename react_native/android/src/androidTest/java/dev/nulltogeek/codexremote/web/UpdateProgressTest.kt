package dev.nulltogeek.codexremote.web

import android.content.Intent
import android.widget.ProgressBar
import androidx.test.core.app.ActivityScenario
import androidx.test.espresso.Espresso.onView
import androidx.test.espresso.action.ViewActions.click
import androidx.test.espresso.assertion.ViewAssertions.matches
import androidx.test.espresso.matcher.RootMatchers.isDialog
import androidx.test.espresso.matcher.ViewMatchers.*
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import java.io.ByteArrayInputStream
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class UpdateProgressTest {
    @Test fun manualCheckAndDownloadShowProgressAndAllowCancellation() = exerciseUpdate(true)
    @Test fun foregroundCheckOffersNewVersionWithoutMenuInteraction() = exerciseUpdate(false)

    private fun exerciseUpdate(manual: Boolean) {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)!!
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val manifest = """{"applicationId":"${ctx.packageName}","versionCode":999,"versionName":"test",
            "size":131072,"minSdk":30,"notes":"","sha256":"${"a".repeat(64)}"}"""
        val releaseCheck = CountDownLatch(1)
        val allowFinish = CountDownLatch(1)
        val halfway = CountDownLatch(1)
        val chunks = object : ByteArrayInputStream(ByteArray(131072)) {
            override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
                if (pos == 65536) {
                    halfway.countDown()
                    check(allowFinish.await(15, TimeUnit.SECONDS))
                }
                return super.read(buffer, offset, length)
            }
        }
        // Keep the automatic startup check out of this manual update scenario.
        val prefs = ctx.getSharedPreferences("apk_updates", 0)
        val previous = prefs.getLong("lastCheck", 0L)
        prefs.edit().putLong("lastCheck", System.currentTimeMillis()).commit()
        try {
            ActivityScenario.launch<ReactWorkspaceActivity>(launch).use { scenario ->
                lateinit var updater: WebApkUpdater
                scenario.onActivity { activity ->
                    updater = WebApkUpdater(activity, null) { url ->
                        object : HttpURLConnection(url) {
                            override fun connect() {}
                            override fun disconnect() {}
                            override fun usingProxy() = false
                            override fun getResponseCode() = 200
                            override fun getInputStream(): InputStream {
                                if (url.path.endsWith(".apk")) return chunks
                                check(releaseCheck.await(15, TimeUnit.SECONDS))
                                return manifest.byteInputStream()
                            }
                        }
                    }
                    if (!manual) prefs.edit().remove("lastCheck").commit()
                    updater.resume()
                    if (manual) updater.check(true)
                }
                try {
                    if (manual) onView(withId(R.id.update_progress)).inRoot(isDialog()).check { v, _ ->
                        assertTrue((v as ProgressBar).isIndeterminate)
                    }
                    if (manual) onView(withId(R.id.update_logo)).inRoot(isDialog()).check(matches(isDisplayed()))
                    releaseCheck.countDown()
                    awaitText("Download update")
                    onView(withText("Download update")).inRoot(isDialog()).perform(click())
                    assertTrue(halfway.await(10, TimeUnit.SECONDS))
                    onView(withId(R.id.update_logo)).inRoot(isDialog()).check(matches(isDisplayed()))
                    onView(withId(R.id.update_progress)).inRoot(isDialog()).check { v, _ ->
                        val bar = v as ProgressBar
                        assertFalse(bar.isIndeterminate)
                        assertEquals(50, bar.progress)
                    }
                    onView(withText("Cancel")).inRoot(isDialog()).perform(click())
                } finally {
                    releaseCheck.countDown()
                    allowFinish.countDown()
                    scenario.onActivity { updater.close() }
                }
            }
        } finally { prefs.edit().putLong("lastCheck", previous).commit() }
    }

    private fun awaitText(text: String) {
        val end = android.os.SystemClock.elapsedRealtime() + 10000
        while (true) {
            try { onView(withText(text)).inRoot(isDialog()).check(matches(isDisplayed())); return }
            catch (e: androidx.test.espresso.NoMatchingViewException) {
                if (android.os.SystemClock.elapsedRealtime() >= end) throw e
                Thread.sleep(50)
            }
        }
    }
}
