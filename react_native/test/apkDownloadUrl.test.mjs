import { test } from 'node:test';
import assert from 'node:assert/strict';
import { apkDownloadUrl } from '../src/apkDownloadUrl.js';

const digest = 'a'.repeat(64);

test('native updates use the active deployment including its nondefault port', () => {
  for (const origin of ['https://codex.geeksun.ir', 'https://workstation.example:8443', 'https://[::1]:8443'])
    assert.equal(apkDownloadUrl(origin, digest), `${origin}/downloads/${digest}.apk`);
});

test('missing or unsafe origin and update hash never open another deployment', () => {
  for (const origin of [undefined, '', 'http://workstation.example', 'https://user@workstation.example',
    'https://workstation.example/', 'https://workstation.example/path', 'https://workstation.example?x',
    'https://workstation.example#x', 'https://workstation.example:0', 'https://workstation.example:443',
    'https://workstation.example:65536', 'https://workstation.example:08443', 'https://workstation.example\\evil',
    'https://workstation.example\n']) assert.equal(apkDownloadUrl(origin, digest), null, String(origin));
  for (const hash of [undefined, '', '../update', 'a'.repeat(63), 'z'.repeat(64), `${digest}?x`, `${digest}\n`])
    assert.equal(apkDownloadUrl('https://workstation.example:8443', hash), null, String(hash));
});
