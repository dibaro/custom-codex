import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

test('foreground recovery reconnects only a visible signed-in disconnected session, never resends', async () => {
  const events = {}, visibilityEvents = {}, calls = [];
  let now = 0;
  const document = { visibilityState: 'visible', addEventListener: (name, fn) => { visibilityEvents[name] = fn; } };
  const window = {
    addEventListener: (name, fn) => { events[name] = fn; },
    dispatchEvent() {},
    workspaceCommand: async (op, params) => { calls.push([op, JSON.parse(params)]); return '{"value":null}'; },
  };
  vm.runInNewContext(readFileSync(new URL('../engine/runtime.js', import.meta.url), 'utf8'), {
    window, document, Date: { now: () => now }, CustomEvent: class {},
  });
  const state = value => window.receiveWorkspaceState(JSON.stringify(value));
  state({ signedIn: false, connected: false });
  await events.online();
  state({ signedIn: true, connected: true });
  await events.pageshow();
  state({ signedIn: true, connected: false });
  document.visibilityState = 'hidden';
  await events.online();
  assert.deepEqual(calls, []);
  document.visibilityState = 'visible';
  await visibilityEvents.visibilitychange();
  await events.pageshow();
  await events.online();
  assert.deepEqual(calls, [['reconnect', {}]]);
  now += 1001;
  await window.resumeWorkspace();
  assert.deepEqual(calls, [['reconnect', {}], ['reconnect', {}]]);
  now += 1001;
  state({ signedIn: false, connected: false });
  await window.resumeWorkspace();
  assert.equal(calls.length, 2);
});
