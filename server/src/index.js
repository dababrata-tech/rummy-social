const http = require('http');
const express = require('express');
const cors = require('cors');
const { Server } = require('socket.io');

const { PORT, CORS_ORIGIN, GAMES, ICE_SERVERS } = require('./config');
const RoomManager = require('./rooms');
const DataStore = require('./store');
const { hashPassword, verifyPassword, signToken, verifyToken } = require('./auth');
const { registerVoiceSignaling } = require('./signaling');
const { registerSocialHandlers } = require('./social');

const app = express();
app.use(cors({ origin: CORS_ORIGIN }));
app.use(express.json());

const store = new DataStore();
const roomManager = new RoomManager();
const presence = new Map(); // userId -> Set<socketId>

function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  const payload = verifyToken(token);
  if (!payload) return res.status(401).json({ ok: false, error: 'Unauthorized' });
  const user = store.findById(payload.sub);
  if (!user) return res.status(401).json({ ok: false, error: 'User not found' });
  req.user = user;
  next();
}

app.get('/health', (_req, res) => {
  res.json({
    ok: true,
    service: 'rummy-server',
    version: '2.0.0',
    games: Object.values(GAMES),
    activeRooms: roomManager.rooms.size,
    onlineUsers: presence.size,
  });
});

app.get('/ice-servers', (_req, res) => {
  res.json({ iceServers: ICE_SERVERS });
});

app.post('/auth/register', (req, res) => {
  const { username, password, displayName, avatar } = req.body || {};
  if (!username || !password || String(password).length < 4) {
    return res.status(400).json({ ok: false, error: 'Username and password (min 4 chars) required' });
  }
  const passwordHash = hashPassword(password);
  const created = store.createUser({ username, passwordHash, displayName, avatar });
  if (!created.ok) return res.status(409).json(created);

  const token = signToken({ sub: created.user.id });
  return res.status(201).json({
    ok: true,
    token,
    user: store.sanitizeUser(created.user),
  });
});

app.post('/auth/login', (req, res) => {
  const { username, password } = req.body || {};
  const user = store.findByUsername(username);
  if (!user || !verifyPassword(password, user.passwordHash)) {
    return res.status(401).json({ ok: false, error: 'Invalid username or password' });
  }
  store.touchLastSeen(user.id);
  const token = signToken({ sub: user.id });
  return res.json({
    ok: true,
    token,
    user: store.sanitizeUser(user),
  });
});

app.get('/auth/me', requireAuth, (req, res) => {
  res.json({ ok: true, user: store.sanitizeUser(req.user) });
});

app.patch('/profile', requireAuth, (req, res) => {
  const { displayName, avatar } = req.body || {};
  const updated = store.updateProfile(req.user.id, { displayName, avatar });
  if (!updated.ok) return res.status(400).json(updated);
  res.json({ ok: true, user: store.sanitizeUser(updated.user) });
});

const server = http.createServer(app);
const io = new Server(server, {
  cors: { origin: CORS_ORIGIN },
});

function emitRoomState(room) {
  io.to(room.code).emit('room:updated', roomManager.getPublicRoomState(room));
}

function recordRoundStatsIfOver(room) {
  const gs = room.gameState;
  if (!gs || gs._statsRecorded) return;
  if (gs.phase !== 'round_over' && gs.phase !== 'match_over') return;
  gs._statsRecorded = true;

  for (const player of room.players) {
    const s = io.sockets.sockets.get(player.id);
    const userId = s?.data?.userId;
    if (!userId) continue;
    const won = gs.winnerId === player.id;
    const pts = gs.roundScores?.[player.id] || 0;
    store.recordMatchResult(userId, { won, points: pts });
    const updatedUser = store.sanitizeUser(store.findById(userId));
    io.to(player.id).emit('profile:updated', { user: updatedUser });
  }
}

function emitGameViews(room) {
  if (!room.gameState) return;
  recordRoundStatsIfOver(room);
  for (const player of room.players) {
    const view = roomManager.getGameViewForPlayer(room, player.id);
    io.to(player.id).emit('game:state', view);
  }
}

function trackPresence(userId, socketId) {
  if (!presence.has(userId)) presence.set(userId, new Set());
  presence.get(userId).add(socketId);
}

function untrackPresence(userId, socketId) {
  const set = presence.get(userId);
  if (!set) return;
  set.delete(socketId);
  if (set.size === 0) {
    presence.delete(userId);
    store.touchLastSeen(userId);
  }
}

io.on('connection', (socket) => {
  const token = socket.handshake.auth?.token;
  const payload = verifyToken(token);
  if (payload && store.findById(payload.sub)) {
    socket.data.userId = payload.sub;
    trackPresence(payload.sub, socket.id);
  }

  registerVoiceSignaling(io, socket, roomManager);
  const social = registerSocialHandlers(io, socket, store, roomManager, presence);

  if (socket.data.userId) {
    social.emitFriendsListTo(socket.data.userId);
    social.notifyFriendsPresence(socket.data.userId);
  }

  function refreshPresenceForRoom(room) {
    if (!room) return;
    for (const p of room.players) {
      const uid = io.sockets.sockets.get(p.id)?.data?.userId;
      if (uid) social.notifyFriendsPresence(uid);
    }
  }

  socket.on('auth:attach', ({ token: newToken } = {}, ack) => {
    const verified = verifyToken(newToken);
    if (!verified || !store.findById(verified.sub)) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Invalid token' });
      return;
    }
    if (socket.data.userId && socket.data.userId !== verified.sub) {
      untrackPresence(socket.data.userId, socket.id);
      social.notifyFriendsPresence(socket.data.userId);
    }
    socket.data.userId = verified.sub;
    trackPresence(verified.sub, socket.id);
    social.emitFriendsListTo(verified.sub);
    social.notifyFriendsPresence(verified.sub);
    if (typeof ack === 'function') {
      ack({ ok: true, user: store.sanitizeUser(store.findById(verified.sub)) });
    }
  });

  socket.on('room:create', ({ gameId = 'indian_rummy', name = 'Player' } = {}, ack) => {
    const user = socket.data.userId ? store.findById(socket.data.userId) : null;
    const res = roomManager.createRoom({
      gameId,
      hostSocketId: socket.id,
      hostName: user ? user.displayName : name,
      isPrivate: true,
    });
    if (!res.ok) {
      if (typeof ack === 'function') ack(res);
      return;
    }
    socket.join(res.room.code);
    emitRoomState(res.room);
    refreshPresenceForRoom(res.room);
    if (typeof ack === 'function') {
      ack({ ok: true, room: roomManager.getPublicRoomState(res.room) });
    }
  });

  socket.on('room:join', ({ code, name = 'Player' } = {}, ack) => {
    const user = socket.data.userId ? store.findById(socket.data.userId) : null;
    const res = roomManager.joinRoom({
      code,
      socketId: socket.id,
      playerName: user ? user.displayName : name,
    });
    if (!res.ok) {
      if (typeof ack === 'function') ack(res);
      return;
    }
    socket.join(res.room.code);
    emitRoomState(res.room);
    refreshPresenceForRoom(res.room);
    if (typeof ack === 'function') {
      ack({ ok: true, room: roomManager.getPublicRoomState(res.room) });
    }
  });

  socket.on('match:quick', ({ gameId = 'indian_rummy', name = 'Player' } = {}, ack) => {
    const user = socket.data.userId ? store.findById(socket.data.userId) : null;
    const res = roomManager.enqueueQuickMatch({
      gameId,
      socketId: socket.id,
      playerName: user ? user.displayName : name,
    });
    if (!res.ok) {
      if (typeof ack === 'function') ack(res);
      return;
    }

    if (res.matched && res.room) {
      for (const p of res.room.players) {
        const s = io.sockets.sockets.get(p.id);
        if (s) s.join(res.room.code);
      }
      io.to(res.room.code).emit('match:found', roomManager.getPublicRoomState(res.room));
      emitRoomState(res.room);
      refreshPresenceForRoom(res.room);
      if (typeof ack === 'function') {
        ack({ ok: true, matched: true, room: roomManager.getPublicRoomState(res.room) });
      }
      return;
    }

    if (typeof ack === 'function') ack(res);
  });

  socket.on('match:cancel', () => {
    roomManager.removeFromQueues(socket.id);
  });

  socket.on('room:leave', (ack) => {
    const left = roomManager.leaveRoom(socket.id);
    if (left) {
      socket.leave(left.code);
      socket.to(left.code).emit('voice:peer-left', { peerId: socket.id });
      if (!left.deleted && left.room) emitRoomState(left.room);
    }
    if (socket.data.userId) social.notifyFriendsPresence(socket.data.userId);
    if (typeof ack === 'function') ack({ ok: true });
  });

  socket.on('game:start', (ack) => {
    const res = roomManager.startGame(socket.id);
    if (!res.ok) {
      if (typeof ack === 'function') ack(res);
      return;
    }
    emitRoomState(res.room);
    emitGameViews(res.room);
    refreshPresenceForRoom(res.room);
    if (typeof ack === 'function') ack({ ok: true });
  });

  socket.on('game:action', (action = {}, ack) => {
    const res = roomManager.handleGameAction(socket.id, action);
    if (!res.ok) {
      if (typeof ack === 'function') ack(res);
      return;
    }
    emitGameViews(res.room);
    if (typeof ack === 'function') ack({ ok: true });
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
    if (!room || !emoji) return;
    const player = room.players.find((p) => p.id === socket.id);
    io.to(room.code).emit('emoji:burst', {
      senderId: socket.id,
      senderName: player ? player.name : 'Player',
      emoji: String(emoji).slice(0, 8),
      timestamp: Date.now(),
    });
  });

  socket.on('disconnect', () => {
    const uid = socket.data.userId;
    const left = roomManager.leaveRoom(socket.id);
    if (left && !left.deleted && left.room) {
      socket.to(left.code).emit('voice:peer-left', { peerId: socket.id });
      emitRoomState(left.room);
    }
    if (uid) {
      untrackPresence(uid, socket.id);
      social.notifyFriendsPresence(uid);
    }
  });
});

if (require.main === module) {
  server.listen(PORT, '0.0.0.0', () => {
    console.log(`Rummy server v2.0.0 listening on http://0.0.0.0:${PORT}`);
  });
}

module.exports = { app, server, io, roomManager, store, presence };
