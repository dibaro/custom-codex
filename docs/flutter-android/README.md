# Flutter migration for Android and web

The browser client runs on the same HTTPS origin as the Custom Codex bridge. Sign in with an existing Custom Codex account. The browser can open saved chats, select projects and models, send and stop turns, handle blocking approvals and questions, upload attachments, and browse or edit registered project files. Drafts stay in IndexedDB for the signed-in account.

Build the browser release from the repository root with Flutter 3.44.9 or a compatible SDK.

```bash
CODEX_FLUTTER_BIN=/path/to/flutter ./scripts/build-web.sh
```

The output is `flutter_client/build/web/`. The wrapper resolves the pinned dependencies, runs Flutter analysis, and builds with local web engine resources. See [local deployment](../local-development.md#deploy-the-flutter-web-client) for bridge and proxy setup. The Kotlin APK remains the installed Android client.

## Install the hosted web client on Android

Run `./scripts/build-local.sh --flutter-web-apk` to build the signed `artifacts/custom-codex-flutter-web.apk`. It installs alongside the Kotlin client as **Custom Codex Web** and loads the deployed Flutter interface at `https://codex.geeksun.ir` using Android System WebView. Connect WireGuard and keep WebView current. The app has its own browser session and local storage.

### Publish an Android Web APK update

Increase `versionCode` and `versionName` in `flutter_client/android_web/build.gradle.kts`, update `docs/release-notes/web-apk.txt`, and run `./scripts/build-local.sh --flutter-web-apk` followed by `./scripts/deploy-web-apk.sh`. The latter verifies the published APK and updates the WireGuard site's `/downloads/web.json` after the APK is available. Preserve the active release's `downloads/` directory, including its manifest, whenever switching Flutter web releases.

From Web APK 0.11.1, Settings → App updates checks immediately. Returning to the app checks at most once every six hours after a successful check. Download and install require user action. Android confirms installation after package, version, checksum and signer verification. Users on 0.11.0 can copy the upgrade link from Settings and install it once in their phone browser.

## Android and web migration plan

Build one Flutter client in `flutter_client/` for Android phones and web browsers. Both clients connect to the existing Node.js bridge and open the same server-side chats and projects. Share the Dart models, Riverpod screen state, and widgets. Give each platform its own session transport, file picker, download handler, and local storage adapter.

| Milestone | Work | Acceptance check |
| --- | --- | --- |
| 1. Sign in and read | Build a development APK and a web build served with the bridge over HTTPS. Implement Android bearer authentication and the proposed browser session flow in the [protocol map](protocol.md). | Sign in to the same test account on Android 11+ and in a desktop browser. Open the same saved chat and verify project grouping and orphaned chats. Refresh the browser and reopen the app. |
| 2. First working chat | Implement model selection, streaming, Send, Stop, approvals, typed answers, and linked image/file cards. | Start a turn on Android and observe it in the browser. From the browser, stop a running turn and answer a question. Exercise the reverse direction, preview an image, and save a file on both platforms. |
| 3. Recovery | Use account-scoped SQLite on Android and IndexedDB on web for drafts and queued work. Coordinate queue dispatch across tabs. | Disconnect after Send and before acknowledgement. Reconnect and verify one message. Open two browser tabs with a queued item and confirm one dispatch. Switch accounts and check draft isolation. |
| 4. Daily use | Port uploads, project editing, queue editing, and admin controls to both. Port Android notifications and the APK updater to the phone. | Upload from each platform, check stale-save rejection across clients, and test the Android updater's signer check. |
| 5. Release | Build both artifacts locally. Rehearse the [Android upgrade](upgrade.md). Stage the web build behind the HTTPS proxy on the deployment host alongside the API and WebSocket routes. | Install over Kotlin 0.10.1 with a draft and paused queue. Open the staged web URL in a fresh browser, sign in, complete a turn, and reload. Publish the verified web assets and APK feed. |

Start from the repository root with a local Flutter SDK. Set Android minimum SDK to 30 and use a development application ID distinct from both Kotlin variants.

```bash
flutter doctor -v
flutter create --platforms=android,web --org dev.nulltogeek --project-name codexremote_flutter flutter_client
cd flutter_client
flutter build apk --debug
flutter build web
```

[Protocol map](protocol.md) · [Android upgrade rehearsal](upgrade.md) · [Copyable Codex prompts](prompts.md)
