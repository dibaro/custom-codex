package dev.nulltogeek.codexremote.web

import java.security.MessageDigest
import java.util.LinkedHashSet

internal data class ResponseAlertTarget(val threadId: String, val origin: String, val account: String)

internal data class ResponseAlert(
    val target: ResponseAlertTarget,
    val turnId: String,
    val title: String,
    val sound: String,
    val soundEnabled: Boolean,
) {
    // Length prefixes keep arbitrary account/turn values from colliding.
    val key: String get() = ResponseAlertPolicy.digest(listOf(target.origin, target.account, target.threadId, turnId))
}

internal enum class ResponseAlertRoute { IGNORE, POPUP, SOUND, SILENT }

/** Transport-independent scope, deduplication and single-sound decisions. */
internal object ResponseAlertPolicy {
    val sounds = listOf("chime", "bell", "ripple", "marimba", "spark")
    private val threadId = Regex("[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}")

    fun validTarget(target: ResponseAlertTarget, configuredOrigin: String): Boolean =
        threadId.matches(target.threadId) && target.origin == configuredOrigin && validToken(target.account)

    fun validToken(value: String): Boolean = value.isNotBlank() && value.length <= 256 && value.none { it.code < 32 || it.code == 127 }

    fun matches(target: ResponseAlertTarget, origin: String, account: String): Boolean =
        target.origin == origin && target.account == account

    fun route(valid: Boolean, fresh: Boolean, requested: Boolean, canPost: Boolean, soundEnabled: Boolean): ResponseAlertRoute = when {
        !valid || !fresh -> ResponseAlertRoute.IGNORE
        requested && canPost -> ResponseAlertRoute.POPUP
        soundEnabled -> ResponseAlertRoute.SOUND
        else -> ResponseAlertRoute.SILENT
    }

    fun channelId(sound: String, soundEnabled: Boolean): String =
        "response_popups_" + if (soundEnabled) sound.takeIf { it in sounds }.orEmpty().ifEmpty { "chime" } else "silent"

    fun digest(parts: List<String>): String = MessageDigest.getInstance("SHA-256")
        .digest(parts.joinToString("") { "${it.length}:$it" }.toByteArray(Charsets.UTF_8))
        .joinToString("") { "%02x".format(it.toInt() and 255) }
}

internal class ResponseAlertLedger(saved: Collection<String>, private val limit: Int = 256) {
    private val keys = LinkedHashSet(saved.filter { Regex("[a-f0-9]{64}").matches(it) }.takeLast(limit))

    fun claim(key: String): Boolean {
        if (!keys.add(key)) return false
        while (keys.size > limit) keys.remove(keys.first())
        return true
    }

    fun snapshot(): List<String> = keys.toList()
}
