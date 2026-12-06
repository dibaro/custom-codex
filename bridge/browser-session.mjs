const cookieName = '__Host-codex-session';
const tokenPattern = /^[A-Za-z0-9_-]{43}$/;

export function configuredBrowserOrigin(value) {
  if (value === undefined || value === '') return null;
  let url;
  try { url = new URL(value); } catch { /* Report the configuration field below. */ }
  if (url?.protocol !== 'https:' || value !== url.origin) {
    throw Error('CODEX_BROWSER_ORIGIN must be an exact HTTPS origin without a trailing slash');
  }
  return value;
}

export function sameBrowserOrigin(req, browserOrigin) {
  return Boolean(browserOrigin) && req.headers.origin === browserOrigin;
}

export function sessionCookie(token, expiresAt) {
  const expiry = token ? 'Expires=' + new Date(expiresAt).toUTCString() : 'Max-Age=0';
  return cookieName + '=' + token + '; Path=/; Secure; HttpOnly; SameSite=Strict; ' + expiry;
}

// Both transports resolve to the existing session store, including socket tracking.
export function sessionToken(req, browserOrigin) {
  const { authorization, origin, cookie } = req.headers;
  if (authorization !== undefined) {
    if (origin !== undefined) return null;
    return /^Bearer ([A-Za-z0-9_-]{43})$/.exec(authorization)?.[1] ?? null;
  }
  if (!browserOrigin || !cookie) return null;
  if (!sameBrowserOrigin(req, browserOrigin)) {
    if (origin !== undefined || req.headers.upgrade || !['GET', 'HEAD'].includes(req.method)) return null;
    const site = req.headers['sec-fetch-site'];
    if (site !== undefined && site !== 'same-origin' && site !== 'none') return null;
  }
  const matches = cookie.split(';').map(part => part.trim()).filter(part => part.startsWith(cookieName + '='));
  if (matches.length !== 1) return null;
  const token = matches[0].slice(cookieName.length + 1);
  return tokenPattern.test(token) ? token : null;
}
