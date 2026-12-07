import { test } from 'node:test';
import assert from 'node:assert/strict';
import { transcriptRows } from '../src/transcript.js';
import { hasRtlLetters, plainText, textDirection } from '../src/textDirection.js';

test('one stable execution group per turn preserves prose, requests, errors and generated outputs', () => {
  const user = { id: 'input', type: 'userMessage', turn: 't' };
  const command = { id: 'command', type: 'commandExecution', turn: 't' };
  const commentary = { id: 'commentary', type: 'agentMessage', turn: 't' };
  const reasoning = { id: 'reason', type: 'reasoning', turn: 't' };
  const question = { id: 'question', type: 'dynamicToolCall', turn: 't', questions: [{ title: 'Choose' }] };
  const failed = { id: 'failed', type: 'commandExecution', turn: 't', exitCode: 1 };
  const output = { id: 'generated', type: 'imageGeneration', turn: 't', files: [{ name: 'image' }] };
  const rows = transcriptRows([user, command, commentary, reasoning, question, failed, output]);
  assert.deepEqual(rows.map(row => row.id), ['input', 'execution:t', 'commentary', 'question', 'failed', 'generated']);
  assert.deepEqual(rows[1].entries, [command, reasoning]);
  const updated = transcriptRows([user, command, commentary, reasoning, { id: 'next', type: 'commandExecution', turn: 't' }]);
  assert.equal(updated[1].id, rows[1].id);
  assert.equal(updated[1].entries.length, 3);
});

test('missing turns never combine unrelated legacy history and different turns remain separate', () => {
  const rows = transcriptRows([
    { id: 'one', type: 'reasoning' }, { id: 'two', type: 'reasoning' },
    { id: 'three', type: 'reasoning', turn: 'a' }, { id: 'four', type: 'reasoning', turn: 'b' },
  ]);
  assert.deepEqual(rows.map(row => row.id), ['execution:one', 'execution:two', 'execution:a', 'execution:b']);
});

test('Persian and mixed prose uses RTL while code, English and numeric content stays LTR', () => {
  for (const text of ['سلام Codex', 'Codex پاسخ را می‌دهد', 'שלום']) assert(hasRtlLetters(text));
  for (const text of ['12345', '۱۲۳۴۵', '., /', 'const value = 2;']) assert(!hasRtlLetters(text));
  assert.equal(textDirection('English و فارسی').writingDirection, 'rtl');
  assert.equal(textDirection('متن', true).writingDirection, 'ltr');
  assert.equal(plainText(['Label ', { props: { children: ['متن', 1] } }]), 'Label متن1');
});
