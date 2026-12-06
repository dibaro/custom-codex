import { createReadStream } from 'node:fs';
import { realpath, stat } from 'node:fs/promises';
import { resolve, extname, sep } from 'node:path';
import { pipeline } from 'node:stream/promises';

const mime = {
  '.html': 'text/html; charset=utf-8', '.js': 'application/javascript', '.json': 'application/json',
  '.wasm': 'application/wasm', '.css': 'text/css', '.svg': 'image/svg+xml', '.png': 'image/png',
  '.ico': 'image/x-icon', '.woff': 'font/woff', '.woff2': 'font/woff2', '.ttf': 'font/ttf',
};

export async function serveWebAsset(req, res, directory) {
  if (!['GET', 'HEAD'].includes(req.method)) return false;
  const raw = req.url.split('?')[0];
  if (!raw.startsWith('/') || raw.startsWith('/v1/') || raw === '/v1' || raw === '/healthz') return false;
  let path;
  try { path = decodeURIComponent(raw); } catch { return false; }
  if (path.includes('\\') || path.includes('\0') || path.split('/').some(part => part.startsWith('.'))) return false;
  try {
    const root = await realpath(directory);
    const file = await realpath(resolve(root, '.' + (path === '/' ? '/index.html' : path)));
    if (!file.startsWith(root + sep)) return false;
    const info = await stat(file);
    if (!info.isFile()) return false;
    const etag = `W/"${info.size.toString(16)}-${info.mtimeMs.toString(16)}"`;
    const headers = {
      'Content-Type': mime[extname(file)] ?? 'application/octet-stream',
      'Cache-Control': 'no-cache', ETag: etag, 'X-Content-Type-Options': 'nosniff',
      'Referrer-Policy': 'same-origin', 'X-Frame-Options': 'DENY'
    };
    const previous = req.headers['if-none-match']?.split(',').map(tag => tag.trim()) ?? [];
    if (previous.includes(etag) || previous.includes(etag.slice(2)) || previous.includes('*')) {
      res.writeHead(304, headers); res.end(); return true;
    }
    res.writeHead(200, { ...headers, 'Content-Length': info.size });
    if (req.method === 'HEAD') res.end();
    else await pipeline(createReadStream(file), res).catch(() => res.destroy());
    return true;
  } catch { return false; }
}
