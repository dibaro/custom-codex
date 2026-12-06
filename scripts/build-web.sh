#!/usr/bin/env bash
set -euo pipefail

project="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
flutter="${CODEX_FLUTTER_BIN:-$project/.downloads/flutter-sdk/bin/flutter}"
if [[ ! -x "$flutter" ]]; then
  flutter="$(command -v flutter || true)"
fi
if [[ -z "$flutter" ]]; then
  echo 'Install Flutter or set CODEX_FLUTTER_BIN to its executable.' >&2
  exit 1
fi

cd "$project/flutter_client"
export PUB_HOSTED_URL="${PUB_HOSTED_URL:-https://pub.flutter-io.cn}"
"$flutter" pub get --enforce-lockfile
"$flutter" analyze --no-pub
"$flutter" build web --release --no-pub --no-web-resources-cdn
