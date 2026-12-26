const test = require('node:test');
const assert = require('node:assert/strict');

const RoomManager = require('../src/rooms');
const { getAppReleaseInfo } = require('../src/config');

test('RoomManager keeps player seated on disconnect and reconnects within grace window', () => {
  const rm = new RoomManager({ reconnectGraceMs: 5000 });
  const c = rm.createRoom({
    gameId: 'indian_rummy',
    hostSocketId: 'sock-1',
    hostPlayerId: 'user-1',
    hostName: 'Rahim',
  });
  rm.joinRoom({
    code: c.room.code,
    socketId: 'sock-2',
    playerId: 'user-2',
    playerName: 'Karim',
  });
  rm.startGame('sock-1');

  const originalHand = [...c.room.gameState.hands['user-1']];
  const disc = rm.markDisconnected('sock-1');
  assert.equal(disc.player.connected, false);
  assert.equal(c.room.status, 'playing');

  const recon = rm.reconnectPlayer('user-1', 'sock-1-new');
  assert.equal(recon.ok, true);
  assert.equal(recon.reconnected, true);
  assert.equal(recon.player.connected, true);
  assert.equal(recon.player.socketId, 'sock-1-new');
  assert.deepEqual(c.room.gameState.hands['user-1'], originalHand);

  // Can take action using new socket ID
  const drawRes = rm.handleGameAction('sock-1-new', { type: 'draw_closed' });
  assert.equal(drawRes.ok, true);
});

test('RoomManager timeout auto-drops in Indian Rummy and auto-arranges in Hazari', () => {
  const rm = new RoomManager({ reconnectGraceMs: 50 });

  // Indian Rummy
  const r = rm.createRoom({
    gameId: 'indian_rummy',
    hostSocketId: 's1',
    hostPlayerId: 'u1',
    hostName: 'A',
  });
  rm.joinRoom({ code: r.room.code, socketId: 's2', playerId: 'u2', playerName: 'B' });
  rm.startGame('s1');
  rm.markDisconnected('s1');
  const outcome = rm.handleDisconnectTimeout('u1');
  assert.equal(outcome.autoAction, 'auto_drop');
  assert.equal(r.room.gameState.dropped.u1, true);
  assert.equal(r.room.gameState.phase, 'round_over');
  assert.equal(r.room.gameState.winnerId, 'u2');

  // Hazari
  const h = rm.createRoom({ gameId: 'hazari', hostSocketId: 'hs1', hostPlayerId: 'hu1', hostName: 'P1' });
  rm.joinRoom({ code: h.room.code, socketId: 'hs2', playerId: 'hu2', playerName: 'P2' });
  rm.joinRoom({ code: h.room.code, socketId: 'hs3', playerId: 'hu3', playerName: 'P3' });
  rm.joinRoom({ code: h.room.code, socketId: 'hs4', playerId: 'hu4', playerName: 'P4' });
  rm.startGame('hs1');
  rm.markDisconnected('hs1');
  const hOutcome = rm.handleDisconnectTimeout('hu1');
  assert.equal(hOutcome.autoAction, 'auto_arrange');
  assert.ok(h.room.gameState.arranged.hu1);
});

test('getAppReleaseInfo returns default and env-overridden metadata', () => {
  const def = getAppReleaseInfo({});
  assert.equal(def.versionCode, 8);
  assert.equal(def.versionName, '1.6.1');
  assert.ok(def.apkUrl.includes('releases/latest/download'));

  const custom = getAppReleaseInfo({
    APP_VERSION_CODE: '5',
    APP_VERSION_NAME: '2.0.0',
    APP_FORCE_UPDATE: 'true',
  });
  assert.equal(custom.versionCode, 5);
  assert.equal(custom.versionName, '2.0.0');
  assert.equal(custom.forceUpdate, true);
});
