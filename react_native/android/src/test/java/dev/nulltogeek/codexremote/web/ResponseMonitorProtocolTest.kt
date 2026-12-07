package dev.nulltogeek.codexremote.web

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ResponseMonitorProtocolTest {
    @Test fun onlyTheExactSessionCookieIsSent() {
        val token = "A".repeat(43)
        val session = "__Host-codex-session=$token"
        assertEquals(session, responseStatusCookie("tracking=value; $session; theme=dark"))
        assertNull(responseStatusCookie("$session; __Host-codex-session=invalid"))
        assertNull(responseStatusCookie("__Host-codex-session=short"))
        assertNull(responseStatusCookie("__Host-codex-session-other=$token"))
        assertNull(responseStatusCookie(null))
    }

    @Test fun theReadUsesTheFixedEndpointAndEscapesOpaqueCursor() {
        val origin = "https://workstation.example:8444"
        assertEquals("$origin/v1/response-completions", responseStatusUrl(origin, null))
        assertEquals("$origin/v1/response-completions?after=abc%3F%26%2F%23",
            responseStatusUrl(origin, "abc?&/#"))
    }
}
