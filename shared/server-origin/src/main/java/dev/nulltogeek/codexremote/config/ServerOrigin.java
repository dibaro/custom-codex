package dev.nulltogeek.codexremote.config;

import java.net.URI;
import java.net.URISyntaxException;
import java.util.Locale;

/** One origin contract for Gradle configuration, Android navigation and updates. */
public final class ServerOrigin {
    public static final String DEFAULT_ORIGIN = "https://codex.geeksun.ir";
    private final String origin;
    private final String host;
    private final int port;

    private ServerOrigin(String origin, String host, int port) {
        this.origin = origin;
        this.host = host;
        this.port = port;
    }

    public static ServerOrigin parse(String value) {
        try {
            if (value == null || value.length() > 2048 || !value.equals(value.trim())) {
                throw new IllegalArgumentException();
            }
            URI uri = new URI(value);
            String host = uri.getHost();
            int port = uri.getPort();
            if (!"https".equals(uri.getScheme()) || host == null || host.isEmpty()
                    || uri.getRawUserInfo() != null || uri.getRawQuery() != null
                    || uri.getRawFragment() != null
                    || (uri.getRawPath() != null && !uri.getRawPath().isEmpty())
                    || port == 0 || port > 65535 || value.indexOf('%') >= 0) {
                throw new IllegalArgumentException();
            }
            String canonical = new URI("https", null, host.toLowerCase(Locale.ROOT),
                    port == 443 ? -1 : port, null, null, null).toASCIIString();
            if (!canonical.equals(value)) throw new IllegalArgumentException();
            return new ServerOrigin(canonical, host.toLowerCase(Locale.ROOT), port < 0 ? 443 : port);
        } catch (URISyntaxException | IllegalArgumentException error) {
            throw new IllegalArgumentException(
                    "codexServerOrigin must be a canonical HTTPS origin, without credentials, path, query or fragment", error);
        }
    }

    public String value() { return origin; }

    /** URLs may contain paths, but never change the configured host or effective port. */
    public boolean matches(String value) {
        try {
            if (value == null) return false;
            URI uri = new URI(value);
            return "https".equalsIgnoreCase(uri.getScheme()) && uri.getHost() != null
                    && host.equalsIgnoreCase(uri.getHost()) && uri.getRawUserInfo() == null
                    && (uri.getPort() < 0 ? 443 : uri.getPort()) == port;
        } catch (URISyntaxException | IllegalArgumentException error) {
            return false;
        }
    }

    public String downloadUrl(String filename) {
        if (filename == null || !filename.matches("[A-Za-z0-9][A-Za-z0-9._-]*")
                || filename.equals(".") || filename.equals("..")) {
            throw new IllegalArgumentException("Invalid update filename");
        }
        return origin + "/downloads/" + filename;
    }

    /** Keep the bundled document's explicit WebSocket CSP on this same origin. */
    public String sessionDocument(String html) {
        String defaultSocket = "wss://" + DEFAULT_ORIGIN.substring("https://".length());
        String configuredSocket = "wss://" + origin.substring("https://".length());
        return html.replace(defaultSocket, configuredSocket);
    }
}
