const test = require('node:test');
const assert = require('node:assert/strict');

const PgStore = require('../src/pgStore');
const { resolveSsl } = require('../src/pgStore');
const { createStore } = require('../src/storeFactory');
const { buildIceServers, hasTurnServer } = require('../src/config');

test('resolveSsl disables SSL for localhost and enables for cloud Postgres', () => {
  assert.equal(resolveSsl('postgres://user:pass@localhost:5432/db'), false);
  assert.deepEqual(resolveSsl('postgres://user:pass@aws-0.pooler.supabase.com:6543/postgres'), {
    rejectUnauthorized: false,
  });
});

test('createStore selects JSON fallback or PgStore based on DATABASE_URL', () => {
  const jsonStore = createStore({ databaseUrl: '' });
  assert.equal(jsonStore.storageType, 'json');

  const pgStore = createStore({ databaseUrl: 'postgres://u:p@localhost:5432/rummy' });
  assert.equal(pgStore.storageType, 'postgres');
  pgStore.close();
});

test('buildIceServers supports STUN default, comma-separated TURN_URLS, and ICE_SERVERS_JSON', () => {
  const stunOnly = buildIceServers({});
  assert.equal(hasTurnServer(stunOnly), false);

  const withTurn = buildIceServers({
    TURN_URLS: 'turn:a.relay.example:3478, turns:b.relay.example:443',
    TURN_USERNAME: 'u1',
    TURN_CREDENTIAL: 'p1',
  });
  assert.equal(hasTurnServer(withTurn), true);
  assert.deepEqual(withTurn[2].urls, ['turn:a.relay.example:3478', 'turns:b.relay.example:443']);
  assert.equal(withTurn[2].username, 'u1');

  const fromJson = buildIceServers({
    ICE_SERVERS_JSON: JSON.stringify([
      { urls: 'stun:stun.example:3478' },
      { urls: 'turns:turn.example:443', username: 'x', credential: 'y' },
    ]),
  });
  assert.equal(fromJson.length, 2);
  assert.equal(hasTurnServer(fromJson), true);
});

test('PgStore initializes schema and executes user/friend/DM queries cleanly', async () => {
  const queries = [];
  const mockPool = {
    async query(sql, params) {
      queries.push({ sql: sql.trim(), params });
      if (sql.includes('SELECT * FROM users WHERE username')) return { rows: [] };
      if (sql.startsWith('INSERT INTO users')) {
        return {
          rows: [
            {
              id: params[0],
              player_tag: params[1],
              username: params[2],
              password_hash: params[3],
              display_name: params[4],
              avatar: params[5],
              games_played: 0,
              games_won: 0,
              total_points: 0,
              created_at: params[6],
              last_seen: params[7],
            },
          ],
        };
      }
      if (sql.startsWith('INSERT INTO direct_messages')) return { rows: [] };
      return { rows: [], rowCount: 1 };
    },
    async end() {},
  };

  const store = new PgStore('postgres://u:p@localhost:5432/rummy', { pool: mockPool });
  await store.init();
  assert.ok(queries[0].sql.includes('CREATE TABLE IF NOT EXISTS users'));

  const created = await store.createUser({
    username: 'sadia',
    passwordHash: 'salt:hash',
    displayName: 'Sadia',
    avatar: '👑',
  });
  assert.equal(created.ok, true);
  assert.equal(created.user.username, 'sadia');
  assert.match(created.user.playerTag, /^RM-\d{6}$/);

  const dm = await store.addDirectMessage('u1', 'u2', 'Hello!');
  assert.equal(dm.text, 'Hello!');
  await store.recordMatchResult('u1', { won: true, points: 40 });
  assert.ok(queries.some((q) => q.sql.includes('UPDATE users') && q.sql.includes('games_won')));
  await store.close();
});
