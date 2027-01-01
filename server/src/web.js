import { createHash } from 'node:crypto';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { extname, join, relative, sep } from 'node:path';
import { promisify } from 'node:util';
import { gzip } from 'node:zlib';

const gzipAsync = promisify(gzip);
const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf',
};
const CSP = [
  "default-src 'self'", "script-src 'self' 'wasm-unsafe-eval'", "style-src 'self' 'unsafe-inline'", "img-src 'self' blob: data:",
  // 앱에 담긴 글꼴에 없는 글자(이모지 등)는 Flutter가 구글 글꼴에서 받아 온다.
  "font-src 'self' https://fonts.gstatic.com", "connect-src 'self' blob: data: https://fonts.gstatic.com",
  "worker-src 'self' blob:", "object-src 'none'", "base-uri 'self'", "frame-ancestors 'none'",
].join('; ');

/** 웹으로 빌드한 앱을 내보낸다. 폴더가 없으면 null. 목록에 있는 파일만 주므로 폴더 밖으로 나갈 수 없다. */
export function webApp(dir) {
  if (!dir || !existsSync(join(dir, 'index.html'))) return null;
  const files = new Map();
  for (const e of readdirSync(dir, { recursive: true, withFileTypes: true })) {
    if (!e.isFile()) continue;
    const full = join(e.parentPath, e.name);
    files.set('/' + relative(dir, full).split(sep).join('/'), { full });
  }

  function load(path, f) {
    return f.ready ??= (async () => {
      const raw = readFileSync(f.full), type = TYPES[extname(path)] ?? 'application/octet-stream';
      return {
        raw, type, etag: '"' + createHash('sha256').update(raw).digest('base64url').slice(0, 22) + '"',
        zip: extname(path) === '.png' ? null : await gzipAsync(raw),
      };
    })();
  }

  return async (req, res, pathname) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') return false;
    let path;
    try { path = decodeURIComponent(pathname); } catch { return false; }
    if (path === '/') path = '/index.html';
    const f = files.get(path);
    if (!f) return false;
    const { raw, type, etag, zip } = await load(path, f);
    // 새로 배포하면 바로 바뀌도록 매번 확인하되, 그대로면 304로 끝낸다.
    const headers = {
      'content-type': type, etag, 'cache-control': 'no-cache', vary: 'accept-encoding', 'x-content-type-options': 'nosniff',
      'referrer-policy': 'no-referrer', ...(path.endsWith('.html') && { 'content-security-policy': CSP }),
    };
    if ((req.headers['if-none-match'] ?? '').replaceAll('W/', '').includes(etag)) { res.writeHead(304, headers).end(); return true; }
    const useZip = zip && /\bgzip\b/.test(req.headers['accept-encoding'] ?? '');
    const body = useZip ? zip : raw;
    res.writeHead(200, { ...headers, 'content-length': body.length, ...(useZip && { 'content-encoding': 'gzip' }) });
    res.end(req.method === 'HEAD' ? undefined : body);
    return true;
  };
}
