import { DatabaseSync } from 'node:sqlite';
import { openSync, closeSync } from 'node:fs';

const select = `SELECT c.thread AS id, c.title, r.serial, r.time, c.unread
  FROM inbox_chats c JOIN inbox_responses r ON r.serial=c.serial`;
const pageSize = 50;

// One database per private runtime, outside the directories mounted into tenant containers.
export class ReplyInbox {
  constructor(file, changed) {
    closeSync(openSync(file, 'a', 0o600));
    this.db = new DatabaseSync(file);
    this.changed = changed;
    this.db.exec(`CREATE TABLE IF NOT EXISTS inbox_responses (
      serial INTEGER PRIMARY KEY AUTOINCREMENT, thread TEXT NOT NULL, turn TEXT NOT NULL, time INTEGER NOT NULL,
      UNIQUE(thread, turn));
      CREATE TABLE IF NOT EXISTS inbox_chats (
      thread TEXT PRIMARY KEY, serial INTEGER UNIQUE NOT NULL, title TEXT NOT NULL DEFAULT '',
      unread INTEGER NOT NULL DEFAULT 1);`);
  }

  unread() { return this.db.prepare('SELECT count(*) AS n FROM inbox_chats WHERE unread=1').get().n; }

  page(before = null) {
    if (before !== null && (!Number.isSafeInteger(before) || before <= 0)) throw Error('Invalid inbox cursor');
    const page = this.db.prepare(select + ' WHERE c.serial < ? ORDER BY c.serial DESC LIMIT ?')
      .all(before ?? Number.MAX_SAFE_INTEGER, pageSize + 1);
    const items = page.slice(0, pageSize);
    return { items, next: page.length > pageSize ? items.at(-1).serial : null, unread: this.unread() };
  }

  notify(id) {
    this.changed({item: this.db.prepare(select + ' WHERE c.thread=?').get(id), unread: this.unread()});
  }

  completions(after = null) {
    if (after !== null && (!Number.isSafeInteger(after) || after < 0)) throw Error('Invalid completion cursor');
    // sqlite_sequence preserves the watermark when the newest chat is deleted.
    const latest = this.db.prepare("SELECT seq FROM sqlite_sequence WHERE name='inbox_responses'").get()?.seq ?? 0;
    if (after === null || after > latest) return { cursor: String(latest), items: [] };
    const items = this.db.prepare(`SELECT r.serial, r.thread AS threadId, r.turn AS turnId,
      c.title, r.time AS completedAt FROM inbox_responses r JOIN inbox_chats c ON c.thread=r.thread
      WHERE r.serial>? ORDER BY r.serial LIMIT ?`).all(after, pageSize);
    return { cursor: String(items.length === pageSize ? items.at(-1).serial : latest), items };
  }

  complete(id, turn, name = '') {
    if (typeof id !== 'string' || !id || typeof turn !== 'string' || !turn) return false;
    this.db.exec('BEGIN IMMEDIATE');
    let inserted;
    try {
      inserted = this.db.prepare('INSERT INTO inbox_responses(thread,turn,time) VALUES(?,?,?) ON CONFLICT(thread,turn) DO NOTHING')
        .run(id, turn, Date.now());
      if (inserted.changes) this.db.prepare(`INSERT INTO inbox_chats(thread,serial,title) VALUES(?,?,?)
        ON CONFLICT(thread) DO UPDATE SET serial=excluded.serial, unread=1,
          title=CASE WHEN excluded.title='' THEN inbox_chats.title ELSE excluded.title END`)
        .run(id, inserted.lastInsertRowid, typeof name === 'string' ? name.trim().slice(0, 200) : '');
      this.db.exec('COMMIT');
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
    if (inserted.changes) this.notify(id);
    return !!inserted.changes;
  }

  rename(id, name) {
    if (typeof id !== 'string' || typeof name !== 'string' || !name.trim()) return;
    const title = name.trim().slice(0, 200);
    if (this.db.prepare('UPDATE inbox_chats SET title=? WHERE thread=? AND title<>?').run(title,id,title).changes)
      this.notify(id);
  }

  serial(id) { return this.db.prepare('SELECT serial FROM inbox_chats WHERE thread=?').get(id)?.serial; }

  read(id, serial) {
    if (typeof id !== 'string' || !Number.isSafeInteger(serial) || serial <= 0) throw Error('Invalid inbox entry');
    if (this.db.prepare('UPDATE inbox_chats SET unread=0 WHERE thread=? AND serial=? AND unread=1').run(id,serial).changes)
      this.notify(id);
  }

  remove(id) {
    if (typeof id !== 'string' || !id) return;
    this.db.exec('BEGIN IMMEDIATE');
    let removed;
    try {
      removed = this.db.prepare('DELETE FROM inbox_chats WHERE thread=?').run(id).changes;
      this.db.prepare('DELETE FROM inbox_responses WHERE thread=?').run(id);
      this.db.exec('COMMIT');
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
    if (removed) this.changed({removed:id, unread:this.unread()});
  }

  close() { this.db.close(); }
}
