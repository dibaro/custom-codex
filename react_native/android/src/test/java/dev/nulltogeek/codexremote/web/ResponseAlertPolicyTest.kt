package dev.nulltogeek.codexremote.web

import org.junit.Assert.*
import org.junit.Test

class ResponseAlertPolicyTest {
    private val origin = "https://workstation.example:8443"
    private val target = ResponseAlertTarget("11111111-1111-4111-8111-111111111111", origin, "owner")

    @Test fun openingAndPostingStayBoundToTheConfiguredHostAndAccount() {
        assertTrue(ResponseAlertPolicy.validTarget(target, origin))
        assertTrue(ResponseAlertPolicy.matches(target, origin, "owner"))
        assertFalse(ResponseAlertPolicy.matches(target, origin, "different-user"))
        assertFalse(ResponseAlertPolicy.matches(target, "https://another.example", "owner"))
        assertFalse(ResponseAlertPolicy.validTarget(target.copy(origin = "https://another.example"), origin))
        assertFalse(ResponseAlertPolicy.validTarget(target.copy(threadId = "../another-chat"), origin))
        assertFalse(ResponseAlertPolicy.validTarget(target.copy(account = ""), origin))
    }

    @Test fun receiptIdentitySeparatesAccountsServersChatsAndTurns() {
        val first = ResponseAlert(target, "turn-1", "Chat", "chime", true)
        val variants = listOf(first.copy(target = target.copy(account = "different")),
            first.copy(target = target.copy(origin = "https://another.example")),
            first.copy(target = target.copy(threadId = "22222222-2222-4222-8222-222222222222")),
            first.copy(turnId = "turn-2"))
        assertEquals(64, first.key.length)
        variants.forEach { assertNotEquals(first.key, it.key) }
        assertNotEquals(ResponseAlertPolicy.digest(listOf("a", "bc")), ResponseAlertPolicy.digest(listOf("ab", "c")))
    }

    @Test fun acceptedReceiptsSurviveReloadAndRemainBounded() {
        val ledger = ResponseAlertLedger(emptyList(), 2)
        val keys = (1..3).map { ResponseAlertPolicy.digest(listOf("$it")) }
        assertTrue(ledger.claim(keys[0]))
        assertFalse(ledger.claim(keys[0]))
        assertTrue(ledger.claim(keys[1]))
        val restored = ResponseAlertLedger(ledger.snapshot(), 2)
        assertFalse(restored.claim(keys[0]))
        assertTrue(restored.claim(keys[2]))
        assertEquals(listOf(keys[1], keys[2]), restored.snapshot())
        assertFalse(restored.claim(keys[1]))
    }

    @Test fun popupOwnsItsSoundAndDuplicatesNeverFallBackToManualAudio() {
        assertEquals(ResponseAlertRoute.POPUP, ResponseAlertPolicy.route(true, true, true, true, true))
        assertEquals(ResponseAlertRoute.POPUP, ResponseAlertPolicy.route(true, true, true, true, false))
        assertEquals(ResponseAlertRoute.IGNORE, ResponseAlertPolicy.route(true, false, true, true, true))
        assertEquals(ResponseAlertRoute.IGNORE, ResponseAlertPolicy.route(false, true, true, true, true))
    }

    @Test fun declinedOrBlockedPopupsPreserveExistingSoundPreference() {
        assertEquals(ResponseAlertRoute.SOUND, ResponseAlertPolicy.route(true, true, false, true, true))
        assertEquals(ResponseAlertRoute.SOUND, ResponseAlertPolicy.route(true, true, true, false, true))
        assertEquals(ResponseAlertRoute.SILENT, ResponseAlertPolicy.route(true, true, true, false, false))
    }

    @Test fun selectedSoundAndSilentModeHaveStableIndependentChannels() {
        val channels = ResponseAlertPolicy.sounds.map { ResponseAlertPolicy.channelId(it, true) }
        assertEquals(5, channels.toSet().size)
        assertFalse(channels.contains(ResponseAlertPolicy.channelId("chime", false)))
        assertEquals(ResponseAlertPolicy.channelId("chime", true), ResponseAlertPolicy.channelId("untrusted", true))
        assertEquals(ResponseAlertPolicy.channelId("chime", false), ResponseAlertPolicy.channelId("bell", false))
    }
}
