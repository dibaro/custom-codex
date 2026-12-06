#!/usr/bin/env bash
# Publish the WebView APK and its discovery manifest to the active Flutter site.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/local-env.sh
node scripts/publish-app-update.mjs docs/release-notes/web-apk.txt --web-apk
feed=artifacts/web-apk-updates
digest=$(node -p "require('./$feed/web.json').sha256")
target=nulltogeek@192.168.1.7
web=/home/nulltogeek/Desktop/nulltogeek/custom-codex/artifacts/web
stage=$(ssh -o BatchMode=yes "$target" "mktemp -d '$web/.apk-publish-XXXXXXXX'")
cleanup() { ssh -o BatchMode=yes "$target" "rm -f -- '$stage/web.json' '$stage/$digest.apk'; rmdir -- '$stage'"; }
trap cleanup EXIT
scp -q "$feed/web.json" "$feed/$digest.apk" "$target:$stage/"
ssh -o BatchMode=yes "$target" python3 - "$web" "$stage" "$digest" <<'PY'
import fcntl, hashlib, json, os, sys
from pathlib import Path
web, stage = map(Path, sys.argv[1:3])
digest = sys.argv[3]
with (web / '.apk-publish.lock').open('a') as lock:
    fcntl.flock(lock, fcntl.LOCK_EX)
    dest = (web / 'current').resolve(strict=True) / 'downloads'
    dest.mkdir(exist_ok=True)
    manifest = json.loads((stage / 'web.json').read_text())
    apk = stage / (digest + '.apk')
    assert manifest['applicationId'] == 'dev.nulltogeek.codexremote.web'
    assert manifest['sha256'] == digest == hashlib.sha256(apk.read_bytes()).hexdigest()
    assert manifest['size'] == apk.stat().st_size
    current = dest / 'web.json'
    if current.exists():
        previous = json.loads(current.read_text())
        if previous['versionCode'] > manifest['versionCode'] or (
                previous['versionCode'] == manifest['versionCode'] and previous['sha256'] != digest):
            sys.exit('Increase the version code before publishing a changed APK.')
        if previous['applicationId'] != manifest['applicationId'] or previous['signerSha256'] != manifest['signerSha256']:
            sys.exit('The package or signer changed.')
    apk.chmod(0o644)
    os.replace(apk, dest / apk.name)
    (stage / 'web.json').chmod(0o644)
    os.replace(stage / 'web.json', current)
PY
curl --noproxy '*' -fsS --max-time 30 'https://codex.geeksun.ir/downloads/web.json' | cmp - "$feed/web.json"
curl --noproxy '*' -fsS --max-time 120 "https://codex.geeksun.ir/downloads/$digest.apk" | sha256sum | cut -d' ' -f1 | grep -Fxq "$digest"
echo "Verified https://codex.geeksun.ir/downloads/$digest.apk"
