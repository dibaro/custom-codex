package dev.nulltogeek.codexremote.config;

import org.junit.Test;
import static org.junit.Assert.*;

public class ServerOriginTest {
    @Test public void preservesDefaultAndSupportsPrivateNonDefaultPorts() {
        assertEquals(ServerOrigin.DEFAULT_ORIGIN, ServerOrigin.parse(ServerOrigin.DEFAULT_ORIGIN).value());
        assertEquals("https://workstation.example:8443", ServerOrigin.parse("https://workstation.example:8443").value());
        assertEquals("https://[::1]:8443", ServerOrigin.parse("https://[::1]:8443").value());
    }

    @Test public void rejectsAmbiguousOrUnsafeConfiguration() {
        String[] invalid = { null, "", "http://workstation.example", "https://user:pass@workstation.example",
                "https://workstation.example/", "https://workstation.example/path", "https://workstation.example?query",
                "https://workstation.example#fragment", " https://workstation.example", "https://workstation.example ",
                "https://workstation.example:443", "HTTPS://workstation.example", "https://WORKSTATION.example",
                "https://workstation.example:0", "https://workstation.example:65536", "https://workstation.example:",
                "https://workstation.example\\evil", "https://workstation%2eexample", "https:///workstation.example",
                "https://[fe80::1%25eth0]" };
        for (String value : invalid) {
            assertThrows(String.valueOf(value), IllegalArgumentException.class, () -> ServerOrigin.parse(value));
        }
    }

    @Test public void navigationMatchesExactHttpsHostAndEffectivePort() {
        ServerOrigin configured = ServerOrigin.parse("https://workstation.example:8443");
        assertTrue(configured.matches("https://workstation.example:8443/mobile/session.html"));
        assertTrue(configured.matches("https://workstation.example:8443/v1/files?id=report%20name"));
        assertTrue(configured.matches("https://WORKSTATION.EXAMPLE:8443/"));
        String[] rejected = { null, "http://workstation.example:8443/", "https://workstation.example/",
                "https://workstation.example:443/", "https://workstation.example:8444/",
                "https://workstation.example.evil.test:8443/", "https://user@workstation.example:8443/",
                "https://workstation.example:8443@evil.test/", "https://workstation.example%2eevil.test:8443/",
                "https://workstation.example:8443\\@evil.test/", "javascript:alert(1)", "//workstation.example:8443/" };
        for (String value : rejected) assertFalse(String.valueOf(value), configured.matches(value));
        ServerOrigin standard = ServerOrigin.parse("https://workstation.example");
        assertTrue(standard.matches("https://workstation.example:443/path"));
        assertFalse(standard.matches("https://workstation.example:8443/path"));
    }

    @Test public void updatePathsCannotEscapeConfiguredOrigin() {
        ServerOrigin configured = ServerOrigin.parse("https://workstation.example:8443");
        assertEquals("https://workstation.example:8443/downloads/web.json", configured.downloadUrl("web.json"));
        assertEquals("https://workstation.example:8443/downloads/abc.apk", configured.downloadUrl("abc.apk"));
        for (String filename : new String[] { "../web.json", "//evil.test", "a/b.apk", "%2f.apk", "a?query", "a#fragment", ".." }) {
            assertThrows(filename, IllegalArgumentException.class, () -> configured.downloadUrl(filename));
        }
    }

    @Test public void bundledSessionUsesConfiguredSecureWebSocketOrigin() {
        String html = "<meta http-equiv=\"Content-Security-Policy\" content=\"connect-src 'self' https: wss://codex.geeksun.ir\">";
        assertEquals(html, ServerOrigin.parse(ServerOrigin.DEFAULT_ORIGIN).sessionDocument(html));
        String configured = ServerOrigin.parse("https://workstation.example:8443").sessionDocument(html);
        assertTrue(configured.contains("wss://workstation.example:8443"));
        assertFalse(configured.contains("wss://codex.geeksun.ir"));
        assertTrue(configured.contains("connect-src 'self' https:"));
    }
}
