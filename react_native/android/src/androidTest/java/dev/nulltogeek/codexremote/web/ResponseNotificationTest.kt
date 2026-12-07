package dev.nulltogeek.codexremote.web

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import java.util.UUID

class ResponseNotificationTest {
    @Test fun channelsRequestHeadsUpAndNotificationContentIsPrivateAndTapsAreImmutable() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        ActivityScenario.launch<ReactWorkspaceActivity>(context.packageManager.getLaunchIntentForPackage(context.packageName)!!).use { scenario ->
            scenario.onActivity { activity ->
                val origin = activity.configuredServerOrigin()
                val helper = ResponseNotifications(activity, origin)
                val manager = activity.getSystemService(NotificationManager::class.java)
                val channel = manager.getNotificationChannel(ResponseAlertPolicy.channelId("bell", true))
                assertEquals(NotificationManager.IMPORTANCE_HIGH, channel.importance)
                assertEquals("android.resource", channel.sound.scheme)
                assertEquals("/raw/bell", channel.sound.path)
                val target = ResponseAlertTarget(UUID.randomUUID().toString(), origin, "fixture-owner")
                val alert = helper.buildNotification("fixture", target, "Codex response ready", "Private chat title", "bell", true)
                assertEquals(Notification.VISIBILITY_PRIVATE, alert.visibility)
                assertFalse(alert.publicVersion.extras.toString().contains("Private chat title"))
                assertEquals(channel.id, alert.channelId)
                if (Build.VERSION.SDK_INT >= 31) assertTrue(alert.contentIntent.isImmutable)
                val permission = Build.VERSION.SDK_INT < 33 || ContextCompat.checkSelfPermission(activity,
                    Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                assertEquals(permission, helper.status().getBoolean("permissionGranted"))
            }
        }
    }

    @Test fun tapTargetsRejectChangedHostsAndDoNotCrossAccountScopes() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        val origin = "https://workstation.example:8443"
        val target = ResponseAlertTarget(UUID.randomUUID().toString(), origin, "fixture-owner")
        val intent = ResponseNotifications.targetIntent(context, target, "fixture")
        assertEquals(target, ResponseNotifications.targetFrom(intent, origin))
        assertNull(ResponseNotifications.targetFrom(intent, "https://different.example"))
        assertFalse(ResponseAlertPolicy.matches(target, origin, "another-account"))
        intent.putExtra(ResponseNotifications.EXTRA_THREAD, "not-a-chat")
        assertNull(ResponseNotifications.targetFrom(intent, origin))
    }

    @Test fun completionDeduplicationPersistsWithoutPostingOrPlayingTwice() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        ActivityScenario.launch<ReactWorkspaceActivity>(context.packageManager.getLaunchIntentForPackage(context.packageName)!!).use { scenario ->
            scenario.onActivity { activity ->
                val prefs = activity.getSharedPreferences("response_notifications", 0)
                val enabled = prefs.getBoolean("enabled", false)
                val saved = prefs.getString("seen", "")
                try {
                    prefs.edit().putBoolean("enabled", false).commit()
                    val origin = activity.configuredServerOrigin()
                    val state = JSONObject().put("signedIn", true).put("serverOrigin", origin).put("accountId", "fixture-owner")
                    val event = JSONObject().put("threadId", UUID.randomUUID().toString()).put("turnId", UUID.randomUUID().toString())
                        .put("origin", origin).put("account", "fixture-owner").put("title", "Fixture").put("sound", "chime").put("soundEnabled", true)
                    val first = ResponseNotifications(activity, origin)
                    val alreadyRunning = ResponseNotifications(activity, origin)
                    assertEquals(ResponseAlertRoute.SOUND, first.complete(event, state))
                    assertEquals(ResponseAlertRoute.IGNORE, first.complete(event, state))
                    assertEquals(ResponseAlertRoute.IGNORE, alreadyRunning.complete(event, state))
                    val restored = ResponseNotifications(activity, origin)
                    assertEquals(ResponseAlertRoute.IGNORE, restored.complete(event, state))
                    assertEquals(ResponseAlertRoute.IGNORE, restored.complete(event,
                        JSONObject(state.toString()).put("accountId", "another-account")))
                } finally { prefs.edit().putBoolean("enabled", enabled).putString("seen", saved).commit() }
            }
        }
    }
}
