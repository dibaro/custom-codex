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

test('Android completion is queued for native handshake once, without a duplicate sound command', () => {
  const events = {}, sent = [], sounds = [];
  const window = { addEventListener(name, fn) { events[name] = fn; },
    dispatchEvent(event) { if (event.type === 'workspace-sound') sounds.push(event.detail); } };
  const document = { addEventListener() {} };
  vm.runInNewContext(readFileSync(new URL('../engine/runtime.js', import.meta.url), 'utf8'), {
    window, document, location: { pathname: '/mobile/session.html' },
    CustomEvent: class { constructor(type, data) { this.type = type; this.detail = data.detail; } },
  });
  const scope = { signedIn: true, serverOrigin: 'https://work.example', accountId: 'owner' };
  window.receiveWorkspaceState(JSON.stringify(scope));
  const completion = { origin: scope.serverOrigin, account: 'owner', threadId: 'thread', turnId: 'turn', sound: 'spark', soundEnabled: true, nativeAndroid: true };
  window.notifyWorkspaceCompletion(JSON.stringify(completion));
  assert.deepEqual(sounds, []);
  window.workspaceHandshake = 'one-time';
  events.message({ data: 'one-time', ports: [{ postMessage: value => sent.push(JSON.parse(value)) }] });
  assert.equal(sent.filter(item => item.completion).length, 1);
  assert.equal(sent.filter(item => item.sound).length, 0);
  assert.equal(sent[0].state != null, true);
  assert.deepEqual(sent[1].completion, completion);
  assert.deepEqual(sounds, []);
});

test('browser retains selected completion sound while stale-account or signed-out notifications are dropped', () => {
  const events = {}, sounds = [];
  const window = { addEventListener(name, fn) { events[name] = fn; },
    dispatchEvent(event) { if (event.type === 'workspace-sound') sounds.push(event.detail); } };
  vm.runInNewContext(readFileSync(new URL('../engine/runtime.js', import.meta.url), 'utf8'), {
    window, document: { addEventListener() {} }, CustomEvent: class { constructor(type, data) { this.type = type; this.detail = data.detail; } },
  });
  window.receiveWorkspaceState(JSON.stringify({ signedIn: true, serverOrigin: 'https://work.example', accountId: 'owner' }));
  const complete = changes => window.notifyWorkspaceCompletion(JSON.stringify({origin:'https://work.example',account:'owner',sound:'bell',soundEnabled:true,...changes}));
  complete({ account: 'other' }); complete({ origin: 'https://other.example' }); complete({ soundEnabled: false });
  assert.deepEqual(sounds, []);
  complete({}); assert.deepEqual(sounds, ['bell']);
  window.receiveWorkspaceState(JSON.stringify({ signedIn: false }));
  complete({}); assert.deepEqual(sounds, ['bell']);
});

test('a pending native completion cannot cross a logout or account switch', () => {
  const events = {}, sent = [];
  const window = { addEventListener(name, fn) { events[name] = fn; }, dispatchEvent() {} };
  vm.runInNewContext(readFileSync(new URL('../engine/runtime.js', import.meta.url), 'utf8'), {
    window, document: { addEventListener() {} }, location: { pathname: '/mobile/session.html' }, CustomEvent: class {},
  });
  window.receiveWorkspaceState(JSON.stringify({signedIn:true,serverOrigin:'https://work.example',accountId:'first'}));
  window.notifyWorkspaceCompletion(JSON.stringify({nativeAndroid:true,origin:'https://work.example',account:'first',sound:'bell',soundEnabled:true}));
  window.receiveWorkspaceState(JSON.stringify({signedIn:true,serverOrigin:'https://work.example',accountId:'second'}));
  window.workspaceHandshake = 'fresh';
  events.message({data:'fresh',ports:[{postMessage:value=>sent.push(JSON.parse(value))}]});
  assert.equal(sent.filter(item=>item.completion).length,0);
});
