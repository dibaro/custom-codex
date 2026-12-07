// React Native's built-in URL implementation has no usable origin/host parser.
// The engine supplies a canonical HTTPS origin; reject anything outside that
// contract instead of falling back to a different deployment's update server.
export function apkDownloadUrl(serverOrigin, sha256) {
  if (typeof serverOrigin !== "string" || typeof sha256 !== "string"
      || sha256.length !== 64 || !/^[a-f0-9]{64}$/i.test(sha256)) return null;
  const match = /^https:\/\/(?:[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?|\[[a-f0-9:.]+\])(?::([1-9][0-9]{0,4}))?$/.exec(serverOrigin);
  if (!match || match[0] !== serverOrigin
      || (match[1] && (Number(match[1]) > 65535 || Number(match[1]) === 443))) return null;
  return `${serverOrigin}/downloads/${sha256}.apk`;
}
