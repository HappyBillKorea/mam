import { test, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { createApp } from '../src/app.js';

const at = (s) => Date.parse(s + '+09:00');
let app, base, clock;
beforeEach(async () => {
  clock = at('2027-01-04T10:00:00'); // 월요일
  app = createApp({ dataDir: ':memory:', now: () => clock });
  await new Promise((r) => app.server.listen(0, r));
  base = `http://127.0.0.1:${app.server.address().port}`;
});
afterEach(() => { app.server.closeAllConnections(); app.server.close(); app.db.close(); });

async function call(method, path, token, body, raw) {
  const r = await fetch(base + path, { method, headers: token ? { authorization: `Bearer ${token}` } : {}, body: raw ?? (body && JSON.stringify(body)) });
  return { status: r.status, ...(r.headers.get('content-type').includes('json') ? await r.json() : { buf: await r.arrayBuffer() }) };
}
async function family(login = 'daughter') {
  const care = (await call('POST', '/api/care/signup', null, { login, password: 'password1', momName: '엄마' })).token;
  const { code } = await call('POST', '/api/care/pair', care);
  const mom = (await call('POST', '/api/mom/pair', null, { code })).token;
  return { care, mom, code };
}
const daily = (time, title = '약 먹기') => ({ title, icon: 'pill', time, repeat: 'daily' });
let n = 0;
const ev = (type, sid, t, data) => ({ id: `event-${++n}-xx`, type, sid, at: at(t), data });

test('연결번호는 한 번만, 10분 안에만 쓸 수 있다', async () => {
  const { care, code } = await family();
  assert.equal((await call('POST', '/api/mom/pair', null, { code })).status, 403);
  const c2 = (await call('POST', '/api/care/pair', care)).code;
  clock += 11 * 60_000;
  assert.equal((await call('POST', '/api/mom/pair', null, { code: c2 })).status, 403);
});

test('보호자는 엄마가 확인한 시각과 마친 시각을 본다', async () => {
  const { care, mom } = await family();
  const { sid } = await call('POST', '/api/care/schedules', care, daily('12:00'));
  clock = at('2027-01-04T12:10:00');
  const done = ev('done', sid, '2027-01-04T12:05:00');
  const events = [ev('seen', sid, '2027-01-04T12:01:00'), ev('seen', sid, '2027-01-04T12:04:00'), done];
  await call('POST', '/api/mom/events', mom, { events });
  await call('POST', '/api/mom/events', mom, { events }); // 재전송해도 중복되지 않는다
  let [i] = (await call('GET', '/api/care/day?date=2027-01-04', care)).items;
  assert.equal(i.seenCount, 2);
  assert.equal(i.seenAt, at('2027-01-04T12:01:00'));
  assert.equal(i.doneAt, done.at);
  await call('POST', '/api/mom/events', mom, { events: [ev('undo', sid, '2027-01-04T12:06:00')] });
  [i] = (await call('GET', '/api/care/day?date=2027-01-04', care)).items;
  assert.equal(i.doneAt, null);
});

test('일정을 고치거나 지워도 지난날 기록은 그대로다', async () => {
  const { care } = await family();
  const { sid } = await call('POST', '/api/care/schedules', care, daily('12:00'));
  clock += 86400_000;
  await call('PUT', `/api/care/schedules/${sid}`, care, daily('20:00', '저녁 약'));
  const old = (await call('GET', '/api/care/day?date=2027-01-04', care)).items;
  const cur = (await call('GET', '/api/care/day?date=2027-01-05', care)).items;
  assert.deepEqual([old.length, old[0].time, cur.length, cur[0].time], [1, '12:00', 1, '20:00']);
  await call('DELETE', `/api/care/schedules/${sid}`, care);
  assert.equal((await call('GET', '/api/care/day?date=2027-01-05', care)).items.length, 0);
  assert.equal((await call('GET', '/api/care/day?date=2027-01-04', care)).items.length, 1);
});

test('이미 지난 시각의 반복 일정은 내일부터, 한 번 일정은 거절', async () => {
  const { care, mom } = await family();
  assert.equal((await call('POST', '/api/care/schedules', care, daily('08:00'))).startsTomorrow, true);
  assert.equal((await call('GET', '/api/care/day?date=2027-01-04', care)).items.length, 0);
  assert.equal((await call('GET', '/api/care/day?date=2027-01-05', care)).items.length, 1);
  assert.equal((await call('POST', '/api/mom/schedules', mom, { title: '병원', time: '09:00', repeat: 'once', date: '2027-01-04' })).status, 400);
});

test('엄마는 직접 넣은 일정만 지울 수 있다', async () => {
  const { care, mom } = await family();
  const a = await call('POST', '/api/care/schedules', care, daily('12:00'));
  const b = await call('POST', '/api/mom/schedules', mom, daily('13:00', '산책'));
  assert.equal((await call('DELETE', `/api/mom/schedules/${a.sid}`, mom)).status, 403);
  assert.equal((await call('DELETE', `/api/mom/schedules/${b.sid}`, mom)).status, 200);
});

test('다른 가족의 자료와 보호자 기능에는 접근할 수 없다', async () => {
  const a = await family('family-a'), b = await family('family-b');
  const { sid } = await call('POST', '/api/care/schedules', a.care, daily('12:00'));
  const jpg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
  const { id } = await call('POST', '/api/care/photos?caption=' + encodeURIComponent('바다'), a.care, null, jpg);
  assert.equal((await call('GET', `/api/photos/${id}`, a.mom)).status, 200);
  assert.equal((await call('GET', `/api/photos/${id}`, b.mom)).status, 404);
  assert.equal((await call('GET', `/api/photos/${id}`)).status, 401);
  assert.equal((await call('DELETE', `/api/care/schedules/${sid}`, b.care)).status, 404);
  assert.equal((await call('GET', '/api/care/state', a.mom)).status, 401);
  await call('POST', '/api/mom/events', b.mom, { events: [ev('done', sid, '2027-01-04T10:00:00')] });
  assert.equal((await call('GET', '/api/care/day', b.care)).events.length, 0);
  assert.equal((await call('POST', '/api/care/photos?caption=x', a.care, null, Buffer.from('<svg>'))).status, 400);
});

test('주간 요약에 놀이 횟수와 일정별 기억 결과가 나온다', async () => {
  const { care, mom } = await family();
  const { sid } = await call('POST', '/api/care/schedules', care, daily('12:00'));
  await call('POST', '/api/mom/events', mom, { events: [
    ev('open', null, '2027-01-04T09:00:00'),
    ev('game', null, '2027-01-04T09:10:00', { game: 'schedule', total: 2, correct: 1, seconds: 40, finished: true, items: [{ sid, ok: true }, { sid, ok: false }] }),
    { id: 'bad', type: 'nope' },
  ] });
  const w = await call('GET', '/api/care/week', care);
  assert.deepEqual(w.days.at(-1), { date: '2027-01-04', total: 1, done: 0, opens: 1, games: 1 });
  assert.deepEqual(w.memory, [{ title: '약 먹기', ok: 1, total: 2 }]);
});

test('비밀번호 추측은 막히고, 계정을 지우면 모두 사라진다', async () => {
  const { care, mom } = await family();
  await call('POST', '/api/care/schedules', care, daily('12:00'));
  assert.equal((await call('POST', '/api/care/delete-account', null, { login: 'daughter', password: 'password1' })).status, 200);
  assert.equal((await call('GET', '/api/mom/state', mom)).status, 401);
  for (const t of ['families', 'schedules', 'sessions']) assert.equal(app.db.prepare(`SELECT COUNT(*) n FROM ${t}`).get().n, 0);
  let last;
  for (let i = 0; i < 16; i++) last = await call('POST', '/api/care/login', null, { login: 'someone', password: 'x' });
  assert.equal(last.status, 429);
});
