import { createHash } from 'node:crypto';
import { outputCitations } from '../output-citations.js';
import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, writeFileSync, symlinkSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { chatFile, chatFileReferences, localChatPath } from '../chat-files.mjs';

test('chat file links support images, spaces, balanced parentheses, sandbox URLs and line suffixes', () => {
  assert.deepEqual(chatFileReferences('![Image](sandbox:/tmp/a.png) [PDF](</tmp/My report.pdf>) [Code](src/a(b).kt:12)'),
    ['sandbox:/tmp/a.png', '/tmp/My report.pdf', 'src/a(b).kt:12']);
  assert.equal(localChatPath('sandbox:/tmp/My%20image.png', '/workspace'), '/tmp/My image.png');
  assert.equal(localChatPath('/workspace/main.py:12', '/workspace'), '/workspace/main.py');
  assert.equal(localChatPath('main.kt:12', '/workspace'), '/workspace/main.kt');
  assert.equal(localChatPath('output/report.pdf', '/workspace'), '/workspace/output/report.pdf');
  assert.throws(() => localChatPath('https://example.com/a', '/workspace'));
});
test('only files referenced by the requested assistant reply can be downloaded', async t => {
  const root = mkdtempSync(join(tmpdir(), 'chat-artifact-')); t.after(() => rmSync(root, { recursive: true, force: true }));
  const bytes = Buffer.from([137,80,78,71,0,1,2,3]); writeFileSync(join(root, 'image.png'), bytes);
  writeFileSync(join(root, 'report.pdf'), '%PDF-fixture'); symlinkSync('/etc/passwd', join(root, 'link'));
  const thread = { cwd: root, turns: [{ id: 'turn', items: [{ id: 'reply', type: 'agentMessage', text: '![Generated](image.png) [Report](report.pdf) [Link](link)' }] }] };
  const context = { call: async (_method, params) => { if (params.threadId !== 'mine') throw Error('Unknown thread'); return { thread }; } };
  const input = { threadId: 'mine', turnId: 'turn', itemId: 'reply', source: 'image.png' };
  assert.deepEqual((await chatFile(context, input)).bytes, bytes);
  assert.equal((await chatFile(context, { ...input, source: 'report.pdf' })).bytes.toString(), '%PDF-fixture');
  await assert.rejects(chatFile(context, { ...input, source: '/etc/passwd' }), { status: 403 });
  await assert.rejects(chatFile(context, { ...input, threadId: 'other-user' }), { status: 404 });
  await assert.rejects(chatFile(context, { ...input, itemId: 'other' }), { status: 403 });
  await assert.rejects(chatFile(context, { ...input, source: 'link' }), { status: 403 });
});
test('native generated images and paginated replies are supported; oversized outputs are rejected', async t => {
  const root = mkdtempSync(join(tmpdir(), 'chat-image-')); t.after(() => rmSync(root, { recursive: true, force: true }));
  const path = join(root, 'generated.png'); writeFileSync(path, Buffer.alloc(8 * 1024 * 1024 + 1));
  const context = { call: async method => method === 'thread/read' ? { thread: { cwd: root, historyMode: 'paginated' } } :
    { data: [{ turnId: 'turn', item: { id: 'image', type: 'imageGeneration', savedPath: path } }] } };
  const input = { threadId: 'thread', turnId: 'turn', itemId: 'image', source: path };
  await assert.rejects(chatFile(context, input), { status: 413 });
  writeFileSync(path, 'image bytes'); assert.equal((await chatFile(context, input)).name, 'generated.png');
});

test('output citations download literal filenames in the original assistant item', async t => {
  const root = mkdtempSync(join(tmpdir(), 'chat-cited-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const name = 'گزارش #1 100%.custom', data = Buffer.from([0, 10, 255]);
  writeFileSync(join(root, name), data);
  const cite = ':codex-file-citation{purpose="output" path="' + name + '"}';
  const example = ':codex-file-citation{path="example.pdf" purpose="output"}';
  const text = ['Report: ' + cite, '`' + example + '`', '~~~', example, '~~~',
    ':codex-file-citation{path="source.pdf" purpose="source"}'].join('\n');
  assert.deepEqual(outputCitations(text).map(ref => ref.path), [name]);
  const item = {id:'item', type:'agentMessage', text};
  const context = {call:async () => ({thread:{cwd:root, turns:[{id:'turn',items:[item]}]}})};
  const ids = {threadId:'thread', turnId:'turn', itemId:'item'};
  const file = createHash('sha256').update(name).digest('hex');
  assert.deepEqual(await chatFile(context, {...ids, source:name}), {bytes:data, name});
  assert.deepEqual(await chatFile(context, {...ids, file}, true), {bytes:data, name});
  await assert.rejects(chatFile(context, {...ids, source:'example.pdf'}), {status:403});
  await assert.rejects(chatFile(context, {...ids, file:'0'.repeat(64)}, true), {status:403});
  item.type = 'userMessage';
  await assert.rejects(chatFile(context, {...ids, file}, true), {status:403});
});
