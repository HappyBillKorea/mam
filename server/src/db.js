import { DatabaseSync } from 'node:sqlite';
import { mkdirSync } from 'node:fs';
import { join } from 'node:path';

export function openDb(dataDir) {
  let file = ':memory:';
  if (dataDir !== ':memory:') {
    mkdirSync(dataDir, { recursive: true });
    file = join(dataDir, 'mam.db');
  }
  const db = new DatabaseSync(file);
  db.exec(`
    PRAGMA journal_mode = WAL;
    PRAGMA foreign_keys = ON;
    PRAGMA secure_delete = ON;
    CREATE TABLE IF NOT EXISTS families (
      id TEXT PRIMARY KEY, login TEXT NOT NULL UNIQUE, pw TEXT NOT NULL,
      mom_name TEXT NOT NULL, level INTEGER NOT NULL DEFAULT 1, created_at INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS sessions (
      token_hash TEXT PRIMARY KEY, family_id TEXT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      role TEXT NOT NULL CHECK (role IN ('care','mom')), created_at INTEGER NOT NULL, last_seen INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS pair_codes (
      code TEXT PRIMARY KEY, family_id TEXT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      expires_at INTEGER NOT NULL
    );
    -- 일정을 고치면 지난날의 기록이 바뀌지 않도록 기간별 판(version)으로 보관한다. sid가 같은 행은 같은 일정이다.
    CREATE TABLE IF NOT EXISTS schedules (
      row INTEGER PRIMARY KEY, sid TEXT NOT NULL,
      family_id TEXT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      title TEXT NOT NULL, icon TEXT NOT NULL, note TEXT NOT NULL, time TEXT NOT NULL,
      repeat TEXT NOT NULL CHECK (repeat IN ('daily','weekly','once')), days TEXT NOT NULL, date TEXT NOT NULL,
      created_by TEXT NOT NULL CHECK (created_by IN ('care','mom')),
      valid_from TEXT NOT NULL, valid_to TEXT
    );
    CREATE INDEX IF NOT EXISTS schedules_family ON schedules(family_id, sid);
    CREATE TABLE IF NOT EXISTS events (
      id TEXT NOT NULL, family_id TEXT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      type TEXT NOT NULL, sid TEXT, title TEXT NOT NULL, date TEXT NOT NULL, at INTEGER NOT NULL,
      data TEXT NOT NULL, PRIMARY KEY (family_id, id)
    );
    CREATE INDEX IF NOT EXISTS events_day ON events(family_id, date, at);
    CREATE TABLE IF NOT EXISTS photos (
      id TEXT PRIMARY KEY, family_id TEXT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
      caption TEXT NOT NULL, year TEXT NOT NULL, mime TEXT NOT NULL, bytes BLOB NOT NULL, created_at INTEGER NOT NULL
    );
    CREATE INDEX IF NOT EXISTS photos_family ON photos(family_id, created_at);
  `);
  return db;
}
