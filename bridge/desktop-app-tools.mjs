import net from 'node:net';
import {lstatSync, readdirSync} from 'node:fs';
import path from 'node:path';
import {randomUUID} from 'node:crypto';

const MAX_FRAME = 8 * 1024 * 1024;
export const isThreadId = value => typeof value === 'string' && /^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(value);
class ConnectError extends Error {}

export function desktopSockets(explicit = process.env.CODEX_DESKTOP_SOCKET) {
  const uid = process.getuid?.();
  if (uid === undefined) throw Error('Desktop companion currently requires Unix sockets');
  const directory = `/tmp/codex-app-tools-${uid}`;
  let files = [];
  if (!explicit) try { files = readdirSync(directory).filter(n => n.endsWith('.sock')).map(n => path.join(directory, n)); } catch {}
  const valid = [...new Set(explicit ? [explicit] : files)].filter(file => {
    try { const stat = lstatSync(file); return stat.isSocket() && stat.uid === uid; } catch { return false; }
  });
  if (!valid.length) throw Error('Open Codex Desktop; no socket owned by this user was found');
  return valid;
}

/** Retry only a connection that failed before any request could be written. */
export async function desktopAppToolRequest(method, params, timeoutMs = 30000, pipe) {
  for (const candidate of desktopSockets(pipe)) {
    try { return await requestPipe(method, params, timeoutMs, candidate); }
    catch (error) { if (!(error instanceof ConnectError)) throw error; }
  }
  throw Error('Codex Desktop is not accepting connections');
}
function requestPipe(method, params, timeoutMs, pipe) {
  const payload = Buffer.from(JSON.stringify({id:1, jsonrpc:'2.0', method, params}));
  if (payload.length > MAX_FRAME) throw Error('Desktop request is too large');
  return new Promise((resolve, reject) => {
    const socket = net.createConnection(pipe);
    let buffer = Buffer.alloc(0), connected = false, settled = false;
    function finish(error, value) { if (settled) return; settled = true; clearTimeout(timer); socket.destroy(); error ? reject(error) : resolve(value); }
    const timer = setTimeout(() => finish(Error('Desktop reply timed out; check the chat before sending again')), timeoutMs);
    socket.on('error', error => finish(connected ? Error('Desktop connection failed after delivery') : new ConnectError(error.message)));
    socket.on('close', () => finish(Error('Desktop connection closed; delivery may have succeeded')));
    socket.on('connect', () => { connected = true; const header = Buffer.alloc(4); header.writeUInt32LE(payload.length); socket.write(Buffer.concat([header, payload])); });
    socket.on('data', chunk => {
      buffer = Buffer.concat([buffer, chunk]);
      if (buffer.length < 4) return;
      const length = buffer.readUInt32LE(0);
      if (!length || length > MAX_FRAME || buffer.length > MAX_FRAME + 4) return finish(Error('Invalid Desktop response size'));
      if (buffer.length < length + 4) return;
      try {
        const reply = JSON.parse(buffer.subarray(4, length + 4).toString('utf8'));
        if (!reply || reply.jsonrpc !== '2.0' || reply.id !== 1 || (!('result' in reply) && !reply.error)) throw Error('Invalid Desktop response');
        if (reply.error) throw Error('Desktop rejected the request');
        finish(null, reply.result);
      } catch { finish(Error('Invalid or rejected Desktop response; check the chat before retrying')); }
    });
  });
}

export function createDesktopTools({callerThreadId = process.env.CODEX_DESKTOP_CALLER_THREAD_ID, request = desktopAppToolRequest} = {}) {
  if (!isThreadId(callerThreadId)) throw Error('CODEX_DESKTOP_CALLER_THREAD_ID must name an existing local Codex chat');
  async function tool(name, args) {
    const result = await request('tools/call', {arguments:args, callerSource:'codex', callId:`custom-codex-${randomUUID()}`, hostId:'local', namespace:'codex_app', threadId:callerThreadId, tool:name, turnId:`custom-codex-${randomUUID()}`});
    if (!result || result.success !== true || !Array.isArray(result.contentItems)) throw Error('Desktop did not confirm the request; check the chat before retrying');
    return result;
  }
  async function json(name, args) {
    const result = await tool(name, args);
    const text = result.contentItems.find(item => item.type === 'inputText')?.text;
    if (typeof text !== 'string') throw Error('Desktop did not return metadata');
    return JSON.parse(text);
  }
  return {tool, json,
    async targetForCwd(cwd) {
      if (!cwd) return {type:'projectless'};
      const result = await json('list_projects', {});
      const project = result.projects?.find(p => p.projectKind === 'local' && p.hostId === 'local' && p.path && path.resolve(p.path) === path.resolve(cwd));
      if (!project) throw Error('Choose a saved local Desktop project');
      return {type:'project', projectId:project.projectId, environment:{type:'local'}};
    },
    async createChat(target, prompt, model, thinking) {
      const result = await json('create_thread', {target, prompt, ...(model ? {model} : {}), ...(thinking ? {thinking} : {})});
      if (!isThreadId(result.threadId)) throw Error('Desktop did not return a ready chat; check Desktop before retrying');
      return result.threadId;
    },
  };
}
export function desktopMessageWithImages(text, images) {
  if (!images.length) return text;
  const attachments = images.map(image => `## ${image.filename.replace(/[\r\n]/gu, ' ')}: ${image.path}\nImage attachment: true`).join('\n\n');
  return `# Files mentioned by the user:\n\n${attachments}\n\nThe attachments above are images. Inspect them with the image-viewing tool before answering.\n\n## My request:\n${text.trim() ? text : 'Describe the attached image.'}`;
}
