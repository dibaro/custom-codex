// Both the chat renderer and the authenticated download route use these exact references.
export function outputCitations(text) {
  if (!text.includes('codex-file-citation{')) return [];
  const result = [];
  let fence = '', inlineTicks = '', offset = 0;
  for (const line of text.split('\n')) {
    const start = offset;
    offset += line.length + 1;
    const marker = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line);
    if (fence) {
      if (marker && marker[1][0] === fence[0] && marker[1].length >= fence.length && !marker[2].trim()) fence = '';
      continue;
    }
    if (marker && !inlineTicks) { fence = marker[1]; continue; }
    if (!line.trim()) inlineTicks = '';
    if (/^(?: {4}|\t)/.test(line)) continue;
    // Attribute values are quoted so filenames may include spaces, Unicode and braces.
    const tokens = /`+|:{1,2}codex-file-citation\{((?:[ \t]*[\w-]+[ \t]*=[ \t]*"(?:\\.|[^"\\])*")+[ \t]*)\}/g;
    let match;
    while ((match = tokens.exec(line))) {
      if (match[0][0] === '`') {
        if (!inlineTicks) inlineTicks = match[0];
        else if (inlineTicks === match[0]) inlineTicks = '';
        continue;
      }
      if (inlineTicks) continue;
      const attrs = new Map();
      try {
        const attributes = /([\w-]+)[ \t]*=[ \t]*("(?:\\.|[^"\\])*")/g;
        let attr;
        while ((attr = attributes.exec(match[1]))) {
          if (attrs.has(attr[1])) { attrs.clear(); break; }
          attrs.set(attr[1], JSON.parse(attr[2]));
        }
      } catch { continue; }
      const path = attrs.get('path');
      if (attrs.get('purpose') !== 'output' || !path || path.length > 4096 ||
          /[\x00-\x1f\x7f]/.test(path) || /^[a-z][a-z0-9+.-]*:/i.test(path) || path.endsWith('/')) continue;
      result.push({start:start + match.index, end:start + match.index + match[0].length, path});
    }
  }
  return result;
}
