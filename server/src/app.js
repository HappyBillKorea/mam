import http from 'node:http';
import { randomBytes, randomInt, randomUUID, createHash, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { openDb } from './db.js';
import { dateOf, timeOf, addDays, occursOn, isDate, isTime } from './time.js';
import { webApp } from './web.js';
import { privacyPage, deletePage } from './pages.js';

const scryptAsync = promisify(scrypt);
const sha = (s) => createHash('sha256').update(s).digest('hex');
const MAX_JSON = 256 * 1024;
const MAX_PHOTO = 8 * 1024 * 1024;
const MAX_PHOTOS = 300;
const MAX_SCHEDULES = 100;
const MIN = 60_000;
const DAY = 86400_000;
const GAMES = ['schedule', 'math', 'money', 'date'];

class HttpError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}
const bad = (m) => { throw new HttpError(400, m); };

function text(v, max, label, required = true) {
  if (v === undefined || v === null) v = '';
  if (typeof v !== 'string') bad(`${label}을(를) 확인해 주세요.`);
  v = v.trim();
  if (required && !v) bad(`${label}을(를) 입력해 주세요.`);
  if (v.length > max) bad(`${label}은(는) ${max}자까지 쓸 수 있어요.`);
  return v;
}

async function hashPw(pw) {
  const salt = randomBytes(16);
  return salt.toString('hex') + ':' + (await scryptAsync(pw, salt, 32)).toString('hex');
}
async function checkPw(pw, stored) {
  const [salt, hash] = stored.split(':');
  return timingSafeEqual(await scryptAsync(pw, Buffer.from(salt, 'hex'), 32), Buffer.from(hash, 'hex'));
}
const DUMMY_PW = '00'.repeat(16) + ':' + '00'.repeat(32);

function password(v) {
  if (typeof v !== 'string' || v.length < 8 || v.length > 100) bad('비밀번호는 8자 이상으로 해 주세요.');
  return v;
}

function photoType(b) {
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return 'image/jpeg';
  if (b.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) return 'image/png';
  if (b.toString('latin1', 0, 4) === 'RIFF' && b.toString('latin1', 8, 12) === 'WEBP') return 'image/webp';
  return null;
}

export function createApp({ dataDir, trustProxy = false, corsOrigin = '', contactEmail = '', webDir = '', now = Date.now }) {
  const db = openDb(dataDir);
  const web = webApp(webDir);
  const cache = new Map();
  const q = (sql) => { let s = cache.get(sql); if (!s) cache.set(sql, s = db.prepare(sql)); return s; };
  const tx = (fn) => {
    db.exec('BEGIN IMMEDIATE');
    try { const r = fn(); db.exec('COMMIT'); return r; } catch (e) { db.exec('ROLLBACK'); throw e; }
  };

  // --- 시도 횟수 제한 (비밀번호·연결번호 추측 방지) ---
  const hits = new Map();
  function limit(key, max) {
    const t = now();
    if (hits.size > 20_000) for (const [k, v] of hits) if (v.until < t) hits.delete(k);
    let h = hits.get(key);
    if (!h || h.until < t) hits.set(key, h = { n: 0, until: t + 10 * MIN });
    if (++h.n > max) throw new HttpError(429, '시도가 너무 많아요. 10분 뒤에 다시 해 주세요.');
  }
  const ipOf = (req) => (trustProxy && req.headers['x-real-ip']) || req.socket.remoteAddress || '';

  // --- 로그인 ---
  function newSession(familyId, role) {
    const token = randomBytes(32).toString('base64url');
    q('INSERT INTO sessions VALUES (?,?,?,?,?)').run(sha(token), familyId, role, now(), now());
    return token;
  }
  function auth(req, role) {
    const m = /^Bearer ([\w-]{43})$/.exec(req.headers.authorization || '');
    const s = m && q(`SELECT s.*, f.mom_name, f.level, f.login, f.pw FROM sessions s JOIN families f ON f.id = s.family_id
      WHERE token_hash = ?`).get(sha(m[1]));
    if (!s || (role && s.role !== role)) throw new HttpError(401, '다시 연결해 주세요.');
    if (now() - s.last_seen > 20_000) q('UPDATE sessions SET last_seen = ? WHERE token_hash = ?').run(now(), s.token_hash);
    return s;
  }

  // --- 일정 ---
  const pub = (s) => ({
    sid: s.sid, title: s.title, icon: s.icon, note: s.note, time: s.time, repeat: s.repeat,
    days: s.days ? s.days.split(',').map(Number) : [], date: s.date, createdBy: s.created_by, validFrom: s.valid_from,
  });
  function parseSchedule(b) {
    const r = {
      title: text(b.title, 40, '할 일'), icon: text(b.icon, 20, '그림', false) || 'etc', note: text(b.note, 200, '메모', false),
      time: b.time, repeat: b.repeat, days: '', date: '',
    };
    if (!isTime(r.time)) bad('시간을 골라 주세요.');
    if (!['daily', 'weekly', 'once'].includes(r.repeat)) bad('반복을 골라 주세요.');
    if (r.repeat === 'weekly') {
      const days = [...new Set(Array.isArray(b.days) ? b.days : [])].filter((d) => Number.isInteger(d) && d >= 0 && d <= 6);
      if (!days.length) bad('요일을 골라 주세요.');
      r.days = days.sort().join(',');
    }
    if (r.repeat === 'once') {
      if (!isDate(b.date)) bad('날짜를 골라 주세요.');
      r.date = b.date;
    }
    return r;
  }
  const currentSchedules = (fid) => q(`SELECT * FROM schedules WHERE family_id = ? AND valid_to IS NULL
    AND (repeat <> 'once' OR date >= ?) ORDER BY time, row`).all(fid, dateOf(now()));
  const insertSchedule = (fid, sid, r, by, from) => q(`INSERT INTO schedules
    (sid,family_id,title,icon,note,time,repeat,days,date,created_by,valid_from,valid_to) VALUES (?,?,?,?,?,?,?,?,?,?,?,NULL)`)
    .run(sid, fid, r.title, r.icon, r.note, r.time, r.repeat, r.days, r.date, by, from);

  function addSchedule(fid, body, by) {
    const r = parseSchedule(body);
    if (currentSchedules(fid).length >= MAX_SCHEDULES) bad('일정이 너무 많아요. 쓰지 않는 일정을 지워 주세요.');
    const today = dateOf(now()), passed = r.time < timeOf(now());
    if (r.repeat === 'once' && (r.date < today || (r.date === today && passed))) bad('이미 지난 시간이에요. 다시 골라 주세요.');
    // 이미 지난 시각의 반복 일정은 내일부터 시작해야 오늘 "안 함"으로 잘못 남지 않는다.
    const from = r.repeat !== 'once' && passed ? addDays(today, 1) : today;
    const sid = randomUUID();
    insertSchedule(fid, sid, r, by, from);
    return { sid, startsTomorrow: from > today };
  }
  function findSchedule(fid, sid) {
    const s = q('SELECT * FROM schedules WHERE family_id = ? AND sid = ? AND valid_to IS NULL').get(fid, sid);
    if (!s) throw new HttpError(404, '일정을 찾을 수 없어요.');
    return s;
  }
  function editSchedule(fid, sid, body) {
    const r = parseSchedule(body), today = dateOf(now());
    if (r.repeat === 'once' && r.date < today) bad('이미 지난 날짜예요. 다시 골라 주세요.');
    tx(() => {
      const old = findSchedule(fid, sid);
      if (old.valid_from >= today) {
        q('UPDATE schedules SET title=?,icon=?,note=?,time=?,repeat=?,days=?,date=? WHERE row=?')
          .run(r.title, r.icon, r.note, r.time, r.repeat, r.days, r.date, old.row);
      } else {
        q('UPDATE schedules SET valid_to=? WHERE row=?').run(addDays(today, -1), old.row);
        insertSchedule(fid, sid, r, old.created_by, today);
      }
    });
  }
  function removeSchedule(fid, sid, onlyBy) {
    const s = findSchedule(fid, sid), today = dateOf(now());
    if (onlyBy && s.created_by !== onlyBy) throw new HttpError(403, '보호자가 넣은 일정은 지울 수 없어요.');
    if (s.valid_from >= today) q('DELETE FROM schedules WHERE row=?').run(s.row);
    else q('UPDATE schedules SET valid_to=? WHERE row=?').run(addDays(today, -1), s.row);
  }

  // --- 기록 ---
  const eventsOn = (fid, from, to) => q('SELECT * FROM events WHERE family_id=? AND date BETWEEN ? AND ? ORDER BY at, rowid')
    .all(fid, from, to).map((e) => ({ id: e.id, type: e.type, sid: e.sid, title: e.title, date: e.date, at: e.at, data: JSON.parse(e.data) }));

  function addEvents(fid, list) {
    if (!Array.isArray(list) || list.length > 200) bad('기록을 확인해 주세요.');
    const t = now();
    tx(() => {
      for (const e of list) {
        // 잘못된 기록 하나 때문에 기기에 쌓인 나머지가 막히지 않도록 그 항목만 건너뛴다.
        if (!e || typeof e.id !== 'string' || !/^[\w-]{8,64}$/.test(e.id)) continue;
        if (!['open', 'seen', 'done', 'undo', 'game', 'photo'].includes(e.type)) continue;
        let at = Number.isSafeInteger(e.at) ? e.at : t;
        if (at > t + MIN) at = t;
        if (at < t - 30 * DAY) continue;
        let sid = null, title = '', data = {};
        if (['seen', 'done', 'undo'].includes(e.type)) {
          const s = typeof e.sid === 'string' && q('SELECT * FROM schedules WHERE family_id=? AND sid=? ORDER BY row DESC').get(fid, e.sid);
          if (!s) continue;
          sid = s.sid; title = s.title;
        } else if (e.type === 'game') {
          const d = e.data || {};
          const n = (v, max) => Math.max(0, Math.min(max, Math.floor(Number(v)) || 0));
          if (!GAMES.includes(d.game)) continue;
          const total = n(d.total, 50);
          data = {
            game: d.game, total, correct: Math.min(total, n(d.correct, 50)), seconds: n(d.seconds, 36000), finished: d.finished === true,
            items: (Array.isArray(d.items) ? d.items : []).slice(0, 50)
              .filter((i) => i && typeof i.sid === 'string').map((i) => ({ sid: i.sid.slice(0, 64), ok: i.ok === true })),
          };
        } else if (e.type === 'photo') {
          data = { count: Math.max(1, Math.min(1000, Math.floor(Number(e.data?.count)) || 1)) };
        }
        q('INSERT OR IGNORE INTO events VALUES (?,?,?,?,?,?,?,?)').run(e.id, fid, e.type, sid, title, dateOf(at), at, JSON.stringify(data));
      }
    });
  }

  function dayReport(fid, date, versions, events) {
    return versions.filter((s) => occursOn(s, date)).sort((a, b) => a.time.localeCompare(b.time)).map((s) => {
      const mine = events.filter((e) => e.date === date && e.sid === s.sid);
      const last = mine.filter((e) => e.type === 'done' || e.type === 'undo').at(-1);
      const seen = mine.filter((e) => e.type === 'seen');
      return { ...pub(s), doneAt: last?.type === 'done' ? last.at : null, seenAt: seen[0]?.at ?? null, seenCount: seen.length };
    });
  }
  const versionsOf = (fid) => q('SELECT * FROM schedules WHERE family_id=?').all(fid);

  function memoryOf(events) {
    const m = {};
    for (const e of events) if (e.type === 'game' && e.data.game === 'schedule') {
      for (const i of e.data.items) { const r = m[i.sid] ??= { ok: 0, total: 0 }; r.total++; if (i.ok) r.ok++; }
    }
    return m;
  }
  const photoList = (fid) => q('SELECT id,caption,year FROM photos WHERE family_id=? ORDER BY created_at, id').all(fid);

  // --- 경로 ---
  const routes = {
    'POST /api/care/signup': async ({ req, body }) => {
      limit('signup:' + ipOf(req), 10);
      const login = text(body.login, 60, '아이디').toLowerCase();
      if (!/^[a-z0-9._@+-]{4,60}$/.test(login)) bad('아이디는 영문과 숫자로 4자 이상 써 주세요.');
      const momName = text(body.momName, 20, '부를 이름');
      const pw = await hashPw(password(body.password));
      const id = randomUUID();
      const r = q('INSERT OR IGNORE INTO families (id,login,pw,mom_name,created_at) VALUES (?,?,?,?,?)').run(id, login, pw, momName, now());
      if (!r.changes) throw new HttpError(409, '이미 쓰고 있는 아이디예요.');
      return { token: newSession(id, 'care') };
    },
    'POST /api/care/login': async ({ req, body }) => {
      const login = String(body.login ?? '').trim().toLowerCase().slice(0, 60);
      limit('login:' + ipOf(req), 30); limit('login:' + login, 15);
      const f = q('SELECT * FROM families WHERE login=?').get(login);
      const ok = await checkPw(String(body.password ?? '').slice(0, 100), f?.pw ?? DUMMY_PW);
      if (!f || !ok) throw new HttpError(403, '아이디나 비밀번호가 맞지 않아요.');
      return { token: newSession(f.id, 'care') };
    },
    'POST /api/mom/pair': ({ req, body }) => {
      limit('pair:' + ipOf(req), 15); limit('pair:all', 300);
      const code = String(body.code ?? '').replace(/\D/g, '');
      const p = q('DELETE FROM pair_codes WHERE code=? RETURNING *').get(code);
      if (!p || p.expires_at < now()) throw new HttpError(403, '번호가 맞지 않아요. 새 번호를 받아 다시 눌러 주세요.');
      return { token: newSession(p.family_id, 'mom') };
    },
    'POST /api/logout': ({ req }) => {
      q('DELETE FROM sessions WHERE token_hash=?').run(auth(req).token_hash);
      return {};
    },

    'GET /api/mom/state': ({ req }) => {
      const s = auth(req, 'mom'), today = dateOf(now());
      return {
        familyId: s.family_id, momName: s.mom_name, level: s.level, schedules: currentSchedules(s.family_id).map(pub),
        events: eventsOn(s.family_id, today, today), photos: photoList(s.family_id),
        memory: memoryOf(eventsOn(s.family_id, addDays(today, -13), today)),
      };
    },
    'POST /api/mom/events': ({ req, body }) => { addEvents(auth(req, 'mom').family_id, body.events); return {}; },
    'POST /api/mom/schedules': ({ req, body }) => addSchedule(auth(req, 'mom').family_id, body, 'mom'),
    'DELETE /api/mom/schedules/:id': ({ req, id }) => { removeSchedule(auth(req, 'mom').family_id, id, 'mom'); return {}; },

    'GET /api/care/state': ({ req }) => {
      const s = auth(req, 'care');
      const dev = q("SELECT COUNT(*) n, MAX(last_seen) seen FROM sessions WHERE family_id=? AND role='mom'").get(s.family_id);
      return {
        login: s.login, momName: s.mom_name, level: s.level, devices: dev.n, lastSync: dev.seen,
        schedules: currentSchedules(s.family_id).map(pub), photos: photoList(s.family_id),
      };
    },
    'GET /api/care/day': ({ req, url }) => {
      const s = auth(req, 'care'), date = url.searchParams.get('date') || dateOf(now());
      if (!isDate(date)) bad('날짜를 확인해 주세요.');
      const events = eventsOn(s.family_id, date, date);
      return { date, items: dayReport(s.family_id, date, versionsOf(s.family_id), events), events };
    },
    'GET /api/care/week': ({ req }) => {
      const s = auth(req, 'care'), today = dateOf(now()), from = addDays(today, -6);
      const events = eventsOn(s.family_id, from, today), versions = versionsOf(s.family_id);
      const days = Array.from({ length: 7 }, (_, i) => {
        const date = addDays(from, i), items = dayReport(s.family_id, date, versions, events);
        const ev = events.filter((e) => e.date === date);
        return {
          date, total: items.length, done: items.filter((i) => i.doneAt).length,
          opens: ev.filter((e) => e.type === 'open').length, games: ev.filter((e) => e.type === 'game').length,
        };
      });
      const names = new Map(versions.map((v) => [v.sid, v.title]));
      const memory = Object.entries(memoryOf(events)).filter(([sid]) => names.has(sid))
        .map(([sid, m]) => ({ title: names.get(sid), ...m })).sort((a, b) => a.ok / a.total - b.ok / b.total);
      return { days, memory };
    },
    'POST /api/care/schedules': ({ req, body }) => addSchedule(auth(req, 'care').family_id, body, 'care'),
    'PUT /api/care/schedules/:id': ({ req, id, body }) => { editSchedule(auth(req, 'care').family_id, id, body); return {}; },
    'DELETE /api/care/schedules/:id': ({ req, id }) => { removeSchedule(auth(req, 'care').family_id, id); return {}; },
    'POST /api/care/photos': ({ req, url, raw }) => {
      const s = auth(req, 'care'), mime = photoType(raw);
      if (!mime) bad('JPG나 PNG 사진을 골라 주세요.');
      const caption = text(url.searchParams.get('caption'), 100, '사진 설명'), year = text(url.searchParams.get('year'), 20, '언제', false);
      if (q('SELECT COUNT(*) n FROM photos WHERE family_id=?').get(s.family_id).n >= MAX_PHOTOS) bad(`사진은 ${MAX_PHOTOS}장까지 넣을 수 있어요.`);
      const id = randomUUID();
      q('INSERT INTO photos VALUES (?,?,?,?,?,?,?)').run(id, s.family_id, caption, year, mime, raw, now());
      return { id };
    },
    'DELETE /api/care/photos/:id': ({ req, id }) => {
      q('DELETE FROM photos WHERE family_id=? AND id=?').run(auth(req, 'care').family_id, id);
      return {};
    },
    'GET /api/photos/:id': ({ req, res, id }) => {
      const p = q('SELECT mime,bytes FROM photos WHERE family_id=? AND id=?').get(auth(req).family_id, id);
      if (!p) throw new HttpError(404, '사진이 없어요.');
      res.writeHead(200, { 'content-type': p.mime, 'cache-control': 'private, max-age=31536000, immutable', 'x-content-type-options': 'nosniff' });
      res.end(p.bytes);
    },
    'POST /api/care/pair': ({ req }) => {
      const s = auth(req, 'care');
      q('DELETE FROM pair_codes WHERE family_id=? OR expires_at<?').run(s.family_id, now());
      for (;;) {
        const code = String(randomInt(1e6)).padStart(6, '0');
        if (q('INSERT OR IGNORE INTO pair_codes VALUES (?,?,?)').run(code, s.family_id, now() + 10 * MIN).changes) return { code };
      }
    },
    'POST /api/care/disconnect': ({ req }) => {
      q("DELETE FROM sessions WHERE family_id=? AND role='mom'").run(auth(req, 'care').family_id);
      return {};
    },
    'POST /api/care/settings': ({ req, body }) => {
      const s = auth(req, 'care'), level = body.level;
      if (![1, 2, 3].includes(level)) bad('난이도를 골라 주세요.');
      q('UPDATE families SET mom_name=?, level=? WHERE id=?').run(text(body.momName, 20, '부를 이름'), level, s.family_id);
      return {};
    },
    'POST /api/care/password': async ({ req, body }) => {
      const s = auth(req, 'care');
      limit('pw:' + s.family_id, 10);
      if (!await checkPw(String(body.old ?? '').slice(0, 100), s.pw)) throw new HttpError(403, '지금 비밀번호가 맞지 않아요.');
      q('UPDATE families SET pw=? WHERE id=?').run(await hashPw(password(body.password)), s.family_id);
      q("DELETE FROM sessions WHERE family_id=? AND role='care' AND token_hash<>?").run(s.family_id, s.token_hash);
      return {};
    },
    // 스토어 심사 요건: 앱 안과 웹 양쪽에서 계정과 자료를 모두 지울 수 있어야 한다.
    'POST /api/care/delete-account': async ({ req, body }) => {
      const login = String(body.login ?? '').trim().toLowerCase().slice(0, 60);
      limit('login:' + ipOf(req), 30); limit('login:' + login, 15);
      const f = q('SELECT * FROM families WHERE login=?').get(login);
      const ok = await checkPw(String(body.password ?? '').slice(0, 100), f?.pw ?? DUMMY_PW);
      if (!f || !ok) throw new HttpError(403, '아이디나 비밀번호가 맞지 않아요.');
      q('DELETE FROM families WHERE id=?').run(f.id);
      return {};
    },
    'GET /health': () => { q('SELECT 1').get(); return { ok: true }; },
    'GET /privacy': ({ res }) => html(res, privacyPage(contactEmail)),
    'GET /delete-account': ({ res }) => html(res, deletePage()),
  };
  const html = (res, body) => {
    res.writeHead(200, {
      'content-type': 'text/html; charset=utf-8', 'x-content-type-options': 'nosniff', 'x-frame-options': 'DENY', 'referrer-policy': 'no-referrer',
    });
    res.end(body);
  };

  async function readBody(req, max) {
    const chunks = []; let size = 0;
    for await (const c of req) {
      if ((size += c.length) > max) throw new HttpError(413, '파일이 너무 커요.');
      chunks.push(c);
    }
    return Buffer.concat(chunks);
  }

  const server = http.createServer(async (req, res) => {
    try {
      if (corsOrigin) {
        res.setHeader('access-control-allow-origin', corsOrigin);
        res.setHeader('access-control-allow-headers', 'authorization, content-type');
        res.setHeader('access-control-allow-methods', 'GET, POST, PUT, DELETE');
        if (req.method === 'OPTIONS') { res.writeHead(204).end(); return; }
      }
      const url = new URL(req.url, 'http://x');
      let handler = routes[`${req.method} ${url.pathname}`], id;
      if (!handler) {
        const m = /^(.*)\/([\w-]{1,64})$/.exec(url.pathname);
        if (m) { handler = routes[`${req.method} ${m[1]}/:id`]; id = m[2]; }
      }
      if (!handler && web && await web(req, res, url.pathname)) return;
      if (!handler) throw new HttpError(404, '찾을 수 없어요.');
      const ctx = { req, res, url, id, body: {} };
      if (req.method === 'POST' || req.method === 'PUT') {
        const isPhoto = url.pathname === '/api/care/photos';
        if (isPhoto) auth(req, 'care');
        ctx.raw = await readBody(req, isPhoto ? MAX_PHOTO : MAX_JSON);
        if (!isPhoto && ctx.raw.length) {
          try { ctx.body = JSON.parse(ctx.raw); } catch { bad('요청을 읽을 수 없어요.'); }
          if (!ctx.body || typeof ctx.body !== 'object') bad('요청을 읽을 수 없어요.');
        }
      }
      const out = await handler(ctx);
      if (!res.writableEnded) {
        res.writeHead(200, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
        res.end(JSON.stringify(out));
      }
    } catch (e) {
      if (!(e instanceof HttpError)) console.error(e);
      if (res.headersSent) { res.destroy(); return; }
      const status = e instanceof HttpError ? e.status : 500;
      res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', ...(status === 413 && { connection: 'close' }) });
      res.end(JSON.stringify({ error: status === 500 ? '잠시 문제가 생겼어요. 다시 해 주세요.' : e.message }));
    }
  });
  return { server, db };
}
