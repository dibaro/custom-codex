import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { ReplyInbox } from '../reply-inbox.mjs';

test('completed chats persist across sessions, deduplicate turns and paginate newest first', () => {
  const dir = mkdtempSync(join(tmpdir(), 'reply-inbox-'));
  const open = name => new ReplyInbox(join(dir, name), () => {});
  let a = open('owner'); const b = open('tenant');
  try {
    for (let i=0; i<51; i++) a.complete(String(i), 'turn1');
    const page = a.page();
    assert.equal(page.items.length, 50);
    assert.deepEqual(a.page(page.next).items.map(x => x.id), ['0']);
    assert.equal(b.page().unread, 0);
    const previous = page.items[0];
    a.rename(previous.id, 'Finished chat');
    a.complete(previous.id, 'turn2');
    a.read(previous.id, previous.serial);
    const latest = a.page().items[0];
    assert.equal(latest.title, 'Finished chat');
    assert.equal(latest.unread, 1);
    a.read(latest.id, latest.serial);
    a.close(); a = open('owner');
    assert.equal(a.complete(latest.id, 'turn1'), false);
    assert.equal(a.page().items[0].unread, 0);
    assert.equal(a.unread(), 50);
  } finally { a.close(); b.close(); rmSync(dir, {recursive:true, force:true}); }
});

test('completion feed baselines without history and preserves its cursor through reads and deletion', () => {
  const dir = mkdtempSync(join(tmpdir(), 'reply-feed-'));
  const box = new ReplyInbox(join(dir, 'feed'), () => {});
  try {
    box.complete('chat', 'old', 'Chat title');
    const baseline = box.completions();
    assert.deepEqual(baseline, {cursor:'1', items:[]});
    box.complete('chat', 'new');
    box.complete('chat', 'new');
    const next = box.completions(Number(baseline.cursor));
    assert.deepEqual(next.items.map(({threadId,turnId,title}) => ({threadId,turnId,title})), [
      {threadId:'chat',turnId:'new',title:'Chat title'},
    ]);
    box.read('chat', box.serial('chat'));
    assert.equal(box.completions(Number(baseline.cursor)).items.length, 1);
    box.remove('chat');
    assert.deepEqual(box.completions(Number(next.cursor)), {cursor:next.cursor,items:[]});
    box.complete('other', 'later');
    assert.equal(box.completions(Number(next.cursor)).items[0].turnId, 'later');
  } finally { box.close(); rmSync(dir, {recursive:true, force:true}); }
});
