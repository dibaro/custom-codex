# Migration prompts for Codex

Run one milestone at a time. OpenAI recommends delegating independent research or checks and notes that each agent consumes additional tokens. For this port, give each agent one question, specific files, and a short return format. Let the parent implement and integrate the result. [Official OpenAI subagent guide](https://learn.chatgpt.com/docs/agent-configuration/subagents)

## Build the first Android and web clients

> Implement milestone 1 in docs/flutter-android/README.md. Use docs/flutter-android/protocol.md for the wire contract. Create flutter_client for Android and web with a distinct Android dev package ID. Implement the browser session contract. Use a disposable account to open the same saved chat from each client. Return the APK path, browser test URL, and checks run.

## Check chat on both platforms

> Review milestone 2 using two read-only subagents. Give one the Dart transport and the Kotlin Send/Stop reference to check Android reconnect and browser refresh after Send. Give the other the Dart timeline and Kotlin question/artifact handling to check answering and file previews. Each should return up to three concrete findings with file locations. Integrate verified fixes once and run the affected tests.

## Rehearse the upgrade

> Follow docs/flutter-android/upgrade.md on a disposable Android device. Record the source and candidate versions, signing match, draft and queue outcomes, account isolation, and updater result. Report pass, fail, or unverified for each. Keep test credentials and signing material out of reports.
