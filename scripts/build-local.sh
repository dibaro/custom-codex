#!/usr/bin/env bash
set -euo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/local-env.sh"
cd "$task_project"

backend_only=false
if [[ "${1:-}" == '--backend-only' ]]; then
  [[ "$#" == 1 ]] || { echo 'Use --backend-only without APK arguments.' >&2; exit 2; }
  backend_only=true
else
  [[ -x "$JAVA_HOME/bin/javac" ]] || { echo 'JDK 17 is missing.' >&2; exit 1; }
  [[ -f "$CODEX_ANDROID_KEYSTORE" ]] || { echo 'The existing APK signing key is missing.' >&2; exit 1; }
fi

npm run check
npm test
if "$backend_only"; then exit 0; fi
if [[ "$#" == 0 || "${1:-}" == '--react-native' ]]; then exec ./scripts/build-react-native.sh; fi
if [[ "${1:-}" == '--flutter-web-apk' ]]; then
  task_gradle_args=()
  if [[ "$CODEX_GOOGLE_CDN" == "1" ]]; then task_gradle_args+=(-PcodexGoogleCdn=true); fi
  ./gradlew "${task_gradle_args[@]}" :flutterWebApk:lintRelease :flutterWebApk:assembleRelease
  mkdir -p artifacts
  cp flutter_client/android_web/build/outputs/apk/release/*-release.apk artifacts/custom-codex-flutter-web.apk
  "$ANDROID_HOME/build-tools/35.0.0/apksigner" verify artifacts/custom-codex-flutter-web.apk
  node scripts/publish-app-update.mjs docs/release-notes/web-apk.txt --web-apk
  exit 0
fi
if [[ "${1:-}" == --legacy-android ]]; then shift; fi
exec ./scripts/build-android.sh "$@"
