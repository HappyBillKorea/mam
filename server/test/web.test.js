import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createApp } from '../src/app.js';

test('웹 앱 파일만 내보내고 API와 섞이지 않는다', async (t) => {
  const root = mkdtempSync(join(tmpdir(), 'mam-')), dir = join(root, 'web');
  mkdirSync(join(dir, 'assets'), { recursive: true });
  writeFileSync(join(root, 'secret.txt'), 'secret');
  writeFileSync(join(dir, 'index.html'), '<title>엄마의 하루</title>');
  writeFileSync(join(dir, 'assets', 'a.js'), 'let a');
  const app = createApp({ dataDir: ':memory:', webDir: dir });
  await new Promise((r) => app.server.listen(0, r));
  const port = app.server.address().port, base = `http://127.0.0.1:${port}`;
  t.after(() => { app.server.closeAllConnections(); app.server.close(); app.db.close(); rmSync(root, { recursive: true }); });

  const home = await fetch(base + '/');
  assert.match(await home.text(), /엄마의 하루/);
  assert.match(home.headers.get('content-security-policy'), /frame-ancestors 'none'/);
  const js = await fetch(base + '/assets/a.js');
  assert.equal(js.headers.get('content-encoding'), 'gzip');
  assert.equal(await js.text(), 'let a');
  const again = await new Promise((r) => http.get({ port, path: '/assets/a.js', headers: { 'if-none-match': js.headers.get('etag') } }, r));
  assert.equal(again.statusCode, 304);
  for (const path of ['/../secret.txt', '/%2e%2e/secret.txt', '/..%2fsecret.txt', '/%']) {
    const r = await new Promise((ok) => http.get({ port, path }, ok));
    assert.equal(r.statusCode, 404, path);
  }
  assert.equal((await fetch(base + '/api/care/state')).status, 401);
  assert.equal((await fetch(base + '/api/nope')).status, 404);
});
