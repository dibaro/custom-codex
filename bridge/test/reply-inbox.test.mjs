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
