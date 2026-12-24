const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const DataStore = require('../src/store');
const { hashPassword, verifyPassword, signToken, verifyToken } = require('../src/auth');

test('Auth password hashing and JWT token verification', () => {
  const hash = hashPassword('secret123');
  assert.equal(verifyPassword('secret123', hash), true);
  assert.equal(verifyPassword('wrongpass', hash), false);

  const token = signToken({ sub: 'user-1' });
  const payload = verifyToken(token);
  assert.equal(payload.sub, 'user-1');
  assert.equal(verifyToken(`${token}x`), null);
});

test('DataStore: register, search, friend request, accept, DM, stats', () => {
  const tmpFile = path.join(os.tmpdir(), `rummy_store_test_${Date.now()}.json`);
  try {
    const store = new DataStore(tmpFile);
    const a = store.createUser({
      username: 'rahim',
      passwordHash: hashPassword('1234'),
      displayName: 'Rahim',
      avatar: '👑',
    });
    const b = store.createUser({
      username: 'karim',
      passwordHash: hashPassword('5678'),
      displayName: 'Karim',
      avatar: '🔥',
    });
    assert.equal(a.ok, true);
    assert.equal(b.ok, true);
    assert.match(a.user.playerTag, /^RM-\d{6}$/);

    // Duplicate username rejected
    assert.equal(
      store.createUser({ username: 'RAHIM', passwordHash: hashPassword('9999') }).ok,
      false
    );

    // Search
    const found = store.searchUsers('karim', a.user.id);
    assert.equal(found.length, 1);
    assert.equal(found[0].id, b.user.id);

    // Friend request & accept
    const req = store.sendFriendRequest(a.user.id, b.user.id);
    assert.equal(req.ok, true);
    const pendingB = store.getPendingRequests(b.user.id);
    assert.equal(pendingB.incoming.length, 1);

    const acc = store.respondFriendRequest(b.user.id, req.request.id, true);
    assert.equal(acc.ok, true);
    assert.equal(store.areFriends(a.user.id, b.user.id), true);

    // Direct message
    const dm = store.addDirectMessage(a.user.id, b.user.id, 'আসসালামু আলাইকুম!');
    assert.equal(dm.text, 'আসসালামু আলাইকুম!');
    assert.equal(store.getDirectMessages(b.user.id, a.user.id).length, 1);

    // Stats update
    store.recordMatchResult(a.user.id, { won: true, points: 50 });
    assert.equal(store.findById(a.user.id).stats.gamesPlayed, 1);
    assert.equal(store.findById(a.user.id).stats.gamesWon, 1);
    assert.equal(store.findById(a.user.id).stats.totalPoints, 50);
  } finally {
    if (fs.existsSync(tmpFile)) fs.unlinkSync(tmpFile);
  }
});
