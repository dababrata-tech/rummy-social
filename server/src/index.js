const http = require('http');
const express = require('express');
const cors = require('cors');
const { Server } = require('socket.io');

const {
  PORT,
  CORS_ORIGIN,
  GAMES,
  ICE_SERVERS,
  TURN_ENABLED,
  getAppReleaseInfo,
} = require('./config');
const RoomManager = require('./rooms');
const { createStore } = require('./storeFactory');
const { hashPassword, verifyPassword, signToken, verifyToken } = require('./auth');
const { registerVoiceSignaling } = require('./signaling');
const { registerSocialHandlers } = require('./social');

const app = express();
app.use(cors({ origin: CORS_ORIGIN }));
app.use(express.json());

const store = createStore();
const roomManager = new RoomManager();
const presence = new Map(); // userId -> Set<socketId>

async function requireAuth(req, res, next) {
  try {
    const header = req.headers.authorization || '';
    const token = header.startsWith('Bearer ') ? header.slice(7) : null;
    const payload = verifyToken(token);
    if (!payload) return res.status(401).json({ ok: false, error: 'Unauthorized' });
    const user = await store.findById(payload.sub);
    if (!user) return res.status(401).json({ ok: false, error: 'User not found' });
    req.user = user;
    next();
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message });
  }
}

app.get('/health', (_req, res) => {
  res.json({
    ok: true,
    service: 'rummy-server',
    version: '2.7.1',
    storage: store.storageType || 'json',
    turnEnabled: TURN_ENABLED,
    games: Object.values(GAMES),
    activeRooms: roomManager.rooms.size,
    onlineUsers: presence.size,
  });
});

app.get('/app/version', (_req, res) => {
  res.json({ ok: true, ...getAppReleaseInfo() });
});

app.get('/ice-servers', (_req, res) => {
  res.json({ iceServers: ICE_SERVERS, turnEnabled: TURN_ENABLED });
});

app.post('/auth/register', async (req, res) => {
  try {
    const { username, password, displayName, avatar } = req.body || {};
    if (!username || !password || String(password).length < 4) {
      return res.status(400).json({ ok: false, error: 'Username and password (min 4 chars) required' });
    }
    const passwordHash = hashPassword(password);
    const created = await store.createUser({ username, passwordHash, displayName, avatar });
    if (!created.ok) return res.status(409).json(created);

    const token = signToken({ sub: created.user.id });
    return res.status(201).json({
      ok: true,
      token,
      user: store.sanitizeUser(created.user),
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
});

app.post('/auth/login', async (req, res) => {
  try {
    const { username, password } = req.body || {};
    const user = await store.findByUsername(username);
    if (!user || !verifyPassword(password, user.passwordHash)) {
      return res.status(401).json({ ok: false, error: 'Invalid username or password' });
    }
    await store.touchLastSeen(user.id);
    const token = signToken({ sub: user.id });
    return res.json({
      ok: true,
      token,
      user: store.sanitizeUser(user),
    });
  } catch (err) {
    return res.status(500).json({ ok: false, error: err.message });
  }
});

app.get('/auth/me', requireAuth, (req, res) => {
  res.json({ ok: true, user: store.sanitizeUser(req.user) });
});

app.patch('/profile', requireAuth, async (req, res) => {
  try {
    const { displayName, avatar } = req.body || {};
    const updated = await store.updateProfile(req.user.id, { displayName, avatar });
    if (!updated.ok) return res.status(400).json(updated);
    res.json({ ok: true, user: store.sanitizeUser(updated.user) });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message });
  }
});

const server = http.createServer(app);
const io = new Server(server, {
  cors: { origin: CORS_ORIGIN },
  pingInterval: 15000,
  pingTimeout: 20000,
});

function emitRoomState(room) {
  io.to(room.code).emit('room:updated', roomManager.getPublicRoomState(room));
}

async function recordRoundStatsIfOver(room) {
  const gs = room.gameState;
  if (!gs || gs._statsRecorded) return;
  if (gs.phase !== 'round_over' && gs.phase !== 'match_over') return;
  gs._statsRecorded = true;

  for (const player of room.players) {
    const user = await store.findById(player.id);
    if (!user) continue;
    const won = gs.winnerId === player.id;
    const pts = gs.roundScores?.[player.id] || 0;
    await store.recordMatchResult(player.id, { won, points: pts });
    if (player.socketId) {
      const updatedUser = store.sanitizeUser(await store.findById(player.id));
      io.to(player.socketId).emit('profile:updated', { user: updatedUser });
    }
  }
}

async function emitGameViews(room) {
  if (!room.gameState) return;
  await recordRoundStatsIfOver(room);
  for (const player of room.players) {
    if (!player.socketId) continue;
    const view = roomManager.getGameViewForPlayer(room, player.id);
    io.to(player.socketId).emit('game:state', view);
  }
}

function trackPresence(userId, socketId) {
  if (!presence.has(userId)) presence.set(userId, new Set());
  presence.get(userId).add(socketId);
}

async function untrackPresence(userId, socketId) {
  const set = presence.get(userId);
  if (!set) return;
  set.delete(socketId);
  if (set.size === 0) {
    presence.delete(userId);
    await store.touchLastSeen(userId);
  }
}

async function tryReconnectIntoActiveRoom(socket, userId) {
  const recon = roomManager.reconnectPlayer(userId, socket.id);
  if (!recon.ok) return false;
  socket.join(recon.room.code);
  emitRoomState(recon.room);
  if (recon.room.status === 'playing' && recon.room.gameState) {
    const view = roomManager.getGameViewForPlayer(recon.room, userId);
    socket.emit('game:state', view);
  }
  return true;
}

io.on('connection', async (socket) => {
  registerVoiceSignaling(io, socket, roomManager);
  const social = registerSocialHandlers(io, socket, store, roomManager, presence);

  const token = socket.handshake.auth?.token;
  const payload = verifyToken(token);
  if (payload) {
    try {
      const existing = await store.findById(payload.sub);
      if (existing) {
        socket.data.userId = payload.sub;
        trackPresence(payload.sub, socket.id);
        await tryReconnectIntoActiveRoom(socket, payload.sub);
        await social.emitFriendsListTo(payload.sub);
        await social.notifyFriendsPresence(payload.sub);
      }
    } catch (err) {
      console.error('Socket handshake auth lookup failed:', err.message);
    }
  }

  async function refreshPresenceForRoom(room) {
    if (!room) return;
    for (const p of room.players) {
      if (p.id) await social.notifyFriendsPresence(p.id);
    }
  }

  socket.on('auth:attach', async ({ token: newToken } = {}, ack) => {
    try {
      const verified = verifyToken(newToken);
      const user = verified ? await store.findById(verified.sub) : null;
      if (!verified || !user) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Invalid token' });
        return;
      }
      if (socket.data.userId && socket.data.userId !== verified.sub) {
        const oldUid = socket.data.userId;
        await untrackPresence(oldUid, socket.id);
        await social.notifyFriendsPresence(oldUid);
      }
      socket.data.userId = verified.sub;
      trackPresence(verified.sub, socket.id);
      const reconnected = await tryReconnectIntoActiveRoom(socket, verified.sub);
      await social.emitFriendsListTo(verified.sub);
      await social.notifyFriendsPresence(verified.sub);
      if (typeof ack === 'function') {
        ack({ ok: true, user: store.sanitizeUser(user), reconnected });
      }
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('room:create', async ({ gameId = 'indian_rummy', name = 'Player' } = {}, ack) => {
    try {
      const user = socket.data.userId ? await store.findById(socket.data.userId) : null;
      const res = roomManager.createRoom({
        gameId,
        hostSocketId: socket.id,
        hostPlayerId: user ? user.id : socket.id,
        hostName: user ? user.displayName : name,
        isPrivate: true,
      });
      if (!res.ok) {
        if (typeof ack === 'function') ack(res);
        return;
      }
      socket.join(res.room.code);
      emitRoomState(res.room);
      await refreshPresenceForRoom(res.room);
      if (typeof ack === 'function') {
        ack({ ok: true, room: roomManager.getPublicRoomState(res.room) });
      }
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('room:join', async ({ code, name = 'Player' } = {}, ack) => {
    try {
      const user = socket.data.userId ? await store.findById(socket.data.userId) : null;
      const res = roomManager.joinRoom({
        code,
        socketId: socket.id,
        playerId: user ? user.id : socket.id,
        playerName: user ? user.displayName : name,
      });
      if (!res.ok) {
        if (typeof ack === 'function') ack(res);
        return;
      }
      socket.join(res.room.code);
      emitRoomState(res.room);
      if (res.room.status === 'playing' && res.room.gameState) {
        await emitGameViews(res.room);
      }
      await refreshPresenceForRoom(res.room);
      if (typeof ack === 'function') {
        ack({ ok: true, room: roomManager.getPublicRoomState(res.room) });
      }
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('match:quick', async ({ gameId = 'indian_rummy', name = 'Player' } = {}, ack) => {
    try {
      const user = socket.data.userId ? await store.findById(socket.data.userId) : null;
      const res = roomManager.enqueueQuickMatch({
        gameId,
        socketId: socket.id,
        playerId: user ? user.id : socket.id,
        playerName: user ? user.displayName : name,
      });
      if (!res.ok) {
        if (typeof ack === 'function') ack(res);
        return;
      }

      if (res.matched && res.room) {
        for (const p of res.room.players) {
          if (!p.socketId) continue;
          const s = io.sockets.sockets.get(p.socketId);
          if (s) s.join(res.room.code);
        }
        io.to(res.room.code).emit('match:found', roomManager.getPublicRoomState(res.room));
        emitRoomState(res.room);
        await refreshPresenceForRoom(res.room);
        if (typeof ack === 'function') {
          ack({ ok: true, matched: true, room: roomManager.getPublicRoomState(res.room) });
        }
        return;
      }

      if (typeof ack === 'function') ack(res);
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('match:cancel', () => {
    roomManager.removeFromQueues(socket.id);
  });

  socket.on('room:leave', async (payloadOrAck, maybeAck) => {
    const ack = typeof payloadOrAck === 'function' ? payloadOrAck : maybeAck;
    const uid = socket.data.userId;
    const left = roomManager.leaveRoom(socket.id, uid);
    if (left) {
      socket.leave(left.code);
      socket.to(left.code).emit('voice:peer-left', { peerId: left.playerId });
      if (!left.deleted && left.room) emitRoomState(left.room);
    }
    if (uid) await social.notifyFriendsPresence(uid);
    if (typeof ack === 'function') ack({ ok: true });
  });

  socket.on('game:start', async (ack) => {
    try {
      const res = roomManager.startGame(socket.id);
      if (!res.ok) {
        if (typeof ack === 'function') ack(res);
        return;
      }
      emitRoomState(res.room);
      await emitGameViews(res.room);
      await refreshPresenceForRoom(res.room);
      if (typeof ack === 'function') ack({ ok: true });
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('game:action', async (action = {}, ack) => {
    try {
      const res = roomManager.handleGameAction(socket.id, action);
      if (!res.ok) {
        if (typeof ack === 'function') ack(res);
        return;
      }
      if (!res.silent) {
        await emitGameViews(res.room);
      }
      if (typeof ack === 'function') ack({ ok: true });
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('chat:send', ({ text, isQuickChat = false } = {}, ack) => {
    const added = roomManager.addChatMessage(socket.id, { text, isQuickChat });
    if (!added) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Unable to send message' });
      return;
    }
    io.to(added.room.code).emit('chat:message', added.message);
    if (typeof ack === 'function') ack({ ok: true, message: added.message });
  });

  socket.on('emoji:send', ({ emoji } = {}) => {
    const room = roomManager.getRoomBySocket(socket.id);
    const player = roomManager.getPlayerBySocket(room, socket.id);
    if (!room || !player || !emoji) return;
    io.to(room.code).emit('emoji:burst', {
      senderId: player.id,
      senderName: player.name,
      emoji: String(emoji).slice(0, 8),
      timestamp: Date.now(),
    });
  });

  socket.on('disconnect', async () => {
    const uid = socket.data.userId;
    const disc = roomManager.markDisconnected(socket.id, async (outcome) => {
      if (outcome.room) {
        io.to(outcome.code).emit('voice:peer-left', { peerId: outcome.playerId });
        emitRoomState(outcome.room);
        if (outcome.room.status === 'playing' && outcome.room.gameState) {
          await emitGameViews(outcome.room);
        }
      }
      if (outcome.playerId) await social.notifyFriendsPresence(outcome.playerId);
    });

    if (disc && disc.room) {
      emitRoomState(disc.room);
    }
    if (uid) {
      await untrackPresence(uid, socket.id);
      await social.notifyFriendsPresence(uid);
    }
  });
});

async function start() {
  await store.init();
  server.listen(PORT, '0.0.0.0', () => {
    console.log(
      `Rummy server v2.2.0 listening on http://0.0.0.0:${PORT} (storage=${store.storageType}, turn=${TURN_ENABLED})`
    );
  });
}

if (require.main === module) {
  start().catch((err) => {
    console.error('Failed to start server:', err);
    process.exit(1);
  });
}

module.exports = { app, server, io, roomManager, store, presence, start };
