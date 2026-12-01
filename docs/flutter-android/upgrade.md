# Upgrading from Kotlin 0.10.1 (code 40)

A side-by-side prototype needs its own application ID and private sandbox. Use it for UI comparisons. Proving data continuity requires replacing the installed Kotlin APK on the same Android profile.

## Read existing Android data

Keep a native adapter around `LocalStore` for the first Flutter release. Read Android SharedPreferences `codex_remote` and `filesDir/history-<account>.json`. Reuse both existing key builders for drafts, attachment metadata, chat/access modes, favorites, notification deduplication and queues. Preserve device preferences. If changing formats, commit the destination and migration marker atomically. Repeat an interrupted import without duplicating entries or overwriting newer edits.

Keep the session encrypted. Native code reads `sessionExpiresAt` and decrypts `session` using AndroidKeyStore alias `codex_remote_pairing` (AES-GCM). Prompt for sign-in on expiry, decryption failure or HTTP 401. Before exposing account data after login, apply `bindAccountIdentity` to the server user ID, including its reused-username cleanup.

## Exercise an actual upgrade

1. On a disposable device/profile install the published release for `dev.nulltogeek.codexremote`. Sign in to a test host. Save a distinctive draft with an attachment and chat options, favorite a chat, and pause a two-item queue. Record their order and payloads.
2. Build a same-package candidate with code above 40 and the existing signer. In Bash, source `scripts/local-env.sh`, then run `"$ANDROID_HOME/build-tools/35.0.0/apksigner" verify --print-certs` on each APK. Compare signer SHA-256 digests. Run `adb install -r candidate.apk` leaving app data intact. Test the separate `.debug` channel against its own predecessor.
3. Launch twice. Verify the valid session, history, favorite, draft, attachment and options survive. Both queue entries retain their IDs, order and settings, and stay paused until Resume. On a separate interrupted-send fixture, verify `sending` restores as `uncertain`. Check history, remove a delivered item or confirm Retry for a missing item, then Resume. Count requests at the test bridge to detect automatic or duplicate sends.
4. Switch accounts and endpoints. Verify isolation and sign back into the original identity. Recreate its username with a new server ID and verify old drafts, queue and history disappear.
5. Repeat from code 40 through Settings → App updates on a staging feed. Check channel, size, SHA-256, SDK, package, version, signer and Android installation confirmation.
