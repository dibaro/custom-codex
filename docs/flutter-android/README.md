# Flutter migration for Android

Port the Kotlin client in `app/` to a sibling `flutter_client/` app. Keep the Node.js bridge, server-owned chat history, Docker isolation, and HTTP/WebSocket contracts. Use the Kotlin client as the reference for each milestone. This is the implementation plan for the port.

| Milestone | Work | Acceptance check |
| --- | --- | --- |
| 1. Read-only APK | Create an Android-only Flutter project. Use a distinct development application ID, a Dart transport layer, Riverpod for screen state, and Android Keystore-backed session storage. | Install alongside Kotlin on Android 11+. Sign in with a test account, open a project chat, and see unassigned chats in their own section. |
| 2. First writable APK | Implement server model selection, streaming, Send, Stop, approvals, typed answers, and linked image/file cards. | On one device, complete a turn, interrupt a second one, answer a question, preview an image, and save a file. |
| 3. Recovery | Persist drafts and the outbound queue in account-scoped SQLite transactions. Reconcile history and outstanding approvals on reconnect. | Drop the socket after Send and before its acknowledgement. Reopen the chat and confirm it contains one copy. Restart with a paused queue and switch accounts. |
| 4. Daily use | Port uploads, queue editing, project editor, admin controls, Android notifications and the APK updater. | Exercise these flows on the same fixtures as Kotlin. Check that the editor rejects a stale save and that the updater rejects a mismatched signer. |
| 5. Production upgrade | Rehearse a signed Android update from 0.10.1 on a disposable device. Integrate Flutter artifacts into the existing local build and update-feed tooling. | Pass the [upgrade rehearsal](upgrade.md), then publish the locally built APK to the existing server when releasing. |

Start milestone 1 from the repository root with a local Flutter SDK. Set the Android minimum SDK to 30 and keep the development package distinct from both Kotlin variants.

```bash
flutter doctor -v
flutter create --platforms=android --org dev.nulltogeek --project-name codexremote_flutter flutter_client
```

[Protocol map](protocol.md) · [Android upgrade rehearsal](upgrade.md) · [Copyable Codex prompts](prompts.md)
