import { DatabaseSync } from 'node:sqlite';
import { join } from 'node:path';

export function readDesktopChatOptions(home, id) {
  try {
    const db = new DatabaseSync(join(home, 'state_5.sqlite'), { readOnly: true });
    try {
      const columns = new Set(db.prepare('PRAGMA table_info(threads)').all().map(row => row.name));
      const model = columns.has('model') ? 'model' : 'NULL AS model';
      const effort = columns.has('reasoning_effort') ? 'reasoning_effort' : 'NULL AS reasoning_effort';
      const row = db.prepare(`SELECT ${model}, ${effort} FROM threads WHERE id=?`).get(id);
      return { model: row?.model, reasoningEffort: row?.reasoning_effort };
    } finally { db.close(); }
  } catch {
    // Older Desktop installations and pending chats can lack saved options.
    return {};
  }
}

export function desktopChatStatus(status) {
  if (typeof status === 'string' && status) return { type: status };
  return typeof status?.type === 'string' ? status : undefined;
}

export function desktopChatList(result) {
  const recent = [...(result.pinnedThreads ?? []), ...(result.threads ?? [])];
  return recent
    .filter(row => row.kind === 'codex' && row.hostId === 'local')
    .map(row => ({ ...row, status: desktopChatStatus(row.status) }));
}
