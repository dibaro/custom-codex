# Android response pop-ups

The React Native Android APK can now post a visual system notification when the
connected session receives a successful response completion. Previously that
client played only a MediaPlayer tone. The browser retains its existing sounds.

## Enable and check

1. Install the updated APK using the same signing key as your existing app.
2. Open **Settings → Notifications → Pop-up when a response finishes**.
3. On Android 13+, allow the system notification permission prompt.
4. Press **Test pop-up**. The Android alert uses the selected sound below it.
5. If Android allows notifications but hides banners, use **Android notification
   settings** and enable **Pop on screen** for that response sound. Android's
   notification policy, silent mode and Do Not Disturb remain in control.

Pop-ups are opt-in, separate from **Sound when a response finishes**. If pop-ups
are off or notification posting is unavailable, existing completion-sound
behavior remains. A posted alert owns its audio through its channel, so the
MediaPlayer does not play the completion a second time. Sound previews remain
explicit previews. Each of the five sounds and silent mode has a stable
high-importance channel; the app respects any channel changes made by the user.

## Tap, account safety and replay

Tapping an alert opens that conversation after the app reconnects to the same
configured HTTPS origin and signed-in account. It can open a chat outside the
current sidebar or project filter. A notification for another account is not
opened in the current account. An immutable PendingIntent carries only scoped
chat identity. The engine validates the origin, account and thread UUID again.
No prompt is sent and no request is approved by a notification tap.

Recent completion identities are hashed and persisted in a bounded ledger;
duplicate/replayed completions do not alert again across an Activity/app restart.
Failed or interrupted turns do not produce success alerts. The Android alert
contains the chat title, not the answer text, and hides the title on the lock
screen. Sign-out, account changes and disabling pop-ups cancel response alerts.

The opt-in also starts a quiet Android foreground monitor for the signed-in
server. It checks the authenticated completion feed while the app is in the
background. The monitoring notification has a **Turn off** action. Android may
stop the service after a force-stop, reboot, battery restriction, or the Android
15 data-sync limit. Reopen the app to resume. The server must remain reachable.

## Checks

- `node --test react_native/test/*.test.mjs` covers browser/native routing,
  handshake buffering, logout/account changes and existing rendering helpers.
- `node react_native/test/response-notification-settings.cjs` exercises the actual
  native settings component with a mock native boundary: opt-in, denied/granted
  permission status, channel guidance, preview and disable.
- The existing full browser fixture checks completion metadata, success-only
  dedup/replay behavior, mute, and a guarded notification tap opening a chat.
- `:reactNativeApk:testReleaseUnitTest` covers scoped identity, persistent ledger,
  popup-vs-sound decisions and sound channels.
- `ResponseNotificationTest` provides device instrumentation checks for channel
  importance, lock-screen privacy, scoped tap and dedup. Compiling these tests
  is separate from executing them on a device; report the two honestly.
