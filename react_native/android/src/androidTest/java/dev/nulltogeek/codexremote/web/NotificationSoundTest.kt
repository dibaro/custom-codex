package dev.nulltogeek.codexremote.web

import android.media.AudioAttributes
import android.media.AudioManager
import android.media.AudioPlaybackConfiguration
import android.os.SystemClock
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.*
import org.junit.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

class NotificationSoundTest {
    @Test fun sessionPreviewPlaysOnNotificationChannel() {
        val ctx = InstrumentationRegistry.getInstrumentation().targetContext
        val audio = ctx.getSystemService(AudioManager::class.java)
        val playback = CountDownLatch(1)
        val callback = object : AudioManager.AudioPlaybackCallback() {
            override fun onPlaybackConfigChanged(configs: MutableList<AudioPlaybackConfiguration>) {
                if (configs.any { it.audioAttributes.usage == AudioAttributes.USAGE_NOTIFICATION_EVENT }) playback.countDown()
            }
        }
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)!!
        ActivityScenario.launch<ReactWorkspaceActivity>(launch).use { scenario ->
            audio.registerAudioPlaybackCallback(callback, null)
            try {
                val deadline = SystemClock.elapsedRealtime() + 15000
                var ready = false
                while (!ready && SystemClock.elapsedRealtime() < deadline) {
                    val read = CountDownLatch(1)
                    scenario.onActivity { activity ->
                        activity.web.evaluateJavascript("""
                            typeof nativePort !== "undefined" && !!nativePort && !!workspaceSnapshot &&
                            !workspaceSnapshot.starting && workspaceSnapshot.soundChoices.length === 5
                        """) { ready = it == "true"; read.countDown() }
                    }
                    assertTrue(read.await(3, TimeUnit.SECONDS))
                    if (!ready) SystemClock.sleep(60)
                }
                assertTrue("The packaged session should offer five sounds", ready)
                scenario.onActivity { it.web.evaluateJavascript("window.codexDispatch('previewSound')", null) }
                assertTrue("Preview should play through Android notification audio", playback.await(5, TimeUnit.SECONDS))
            } finally {
                audio.unregisterAudioPlaybackCallback(callback)
            }
        }
    }
}
