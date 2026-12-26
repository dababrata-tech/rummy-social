const crypto = require('crypto');
const { MAX_CHAT_HISTORY, ROOM_CODE_LENGTH, RECONNECT_GRACE_MS } = require('./config');
const { getGameEngine } = require('./games');

const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

class RoomManager {
  constructor({ reconnectGraceMs = RECONNECT_GRACE_MS } = {}) {
    this.reconnectGraceMs = reconnectGraceMs;
    this.rooms = new Map(); // code -> room
    this.socketToRoom = new Map(); // socketId -> code
    this.playerToRoom = new Map(); // playerId -> code
    this.quickMatchQueues = new Map(); // gameId -> Array<{ socketId, playerId, name }>
    this.disconnectTimers = new Map(); // playerId -> Timeout
  }

  generateRoomCode() {
    let code = '';
    do {
      code = '';
      for (let i = 0; i < ROOM_CODE_LENGTH; i += 1) {
        code += CODE_CHARS[crypto.randomInt(CODE_CHARS.length)];
      }
    } while (this.rooms.has(code));
    return code;
  }

  _clearTimer(playerId) {
    const t = this.disconnectTimers.get(playerId);
    if (t) {
      clearTimeout(t);
      this.disconnectTimers.delete(playerId);
    }
  }

  getPlayerIdForSocket(socketId) {
    const room = this.getRoomBySocket(socketId);
    if (!room) return null;
    const player = room.players.find((p) => p.socketId === socketId);
    return player ? player.id : null;
  }

  getPlayerBySocket(room, socketId) {
    if (!room) return null;
    return room.players.find((p) => p.socketId === socketId) || null;
  }

  getPlayerById(room, playerId) {
    if (!room) return null;
    return room.players.find((p) => p.id === playerId) || null;
  }

  createRoom({ gameId, hostSocketId, hostPlayerId, hostName, isPrivate = true }) {
    const engine = getGameEngine(gameId);
    if (!engine) return { ok: false, error: `Unsupported game: ${gameId}` };

    const pid = hostPlayerId || hostSocketId;
    this.leaveRoom(hostSocketId, pid);
    const code = this.generateRoomCode();
    const room = {
      code,
      gameId,
      isPrivate,
      hostId: pid,
      players: [
        {
          id: pid,
          socketId: hostSocketId,
          name: (hostName || 'Player 1').trim() || 'Player 1',
          connected: true,
          disconnectedAt: null,
        },
      ],
      chat: [],
      voicePeers: new Map(), // playerId -> { muted: boolean, speaking: boolean }
      gameState: null,
      status: 'waiting', // waiting | playing
      createdAt: Date.now(),
    };
    this.rooms.set(code, room);
    this.socketToRoom.set(hostSocketId, code);
    this.playerToRoom.set(pid, code);
    return { ok: true, room };
  }

  joinRoom({ code, socketId, playerId, playerName }) {
    const normalized = String(code || '').trim().toUpperCase();
    const room = this.rooms.get(normalized);
    if (!room) return { ok: false, error: 'Room not found' };

    const pid = playerId || socketId;
    const existing = this.getPlayerById(room, pid);
    if (existing) {
      return this.reconnectPlayer(pid, socketId);
    }

    const engine = getGameEngine(room.gameId);
    if (room.status === 'playing') {
      return { ok: false, error: 'Game has already started' };
    }
    if (room.players.length >= engine.maxPlayers) {
      return { ok: false, error: 'Room is full' };
    }

    this.leaveRoom(socketId, pid);
    room.players.push({
      id: pid,
      socketId,
      name: (playerName || '').trim() || `Player ${room.players.length + 1}`,
      connected: true,
      disconnectedAt: null,
    });
    this.socketToRoom.set(socketId, normalized);
    this.playerToRoom.set(pid, normalized);
    return { ok: true, room };
  }

  reconnectPlayer(playerId, newSocketId) {
    const code = this.playerToRoom.get(playerId);
    if (!code) return { ok: false, error: 'No active room' };
    const room = this.rooms.get(code);
    if (!room) {
      this.playerToRoom.delete(playerId);
      return { ok: false, error: 'Room expired' };
    }
    const player = this.getPlayerById(room, playerId);
    if (!player) {
      this.playerToRoom.delete(playerId);
      return { ok: false, error: 'Seat expired' };
    }

    this._clearTimer(playerId);
    if (player.socketId && player.socketId !== newSocketId) {
      this.socketToRoom.delete(player.socketId);
    }
    player.socketId = newSocketId;
    player.connected = true;
    player.disconnectedAt = null;
    this.socketToRoom.set(newSocketId, code);
    return { ok: true, reconnected: true, room, player };
  }

  markDisconnected(socketId, onTimeout) {
    this.removeFromQueues(socketId);
    const code = this.socketToRoom.get(socketId);
    if (!code) return null;

    this.socketToRoom.delete(socketId);
    const room = this.rooms.get(code);
    if (!room) return null;

    const player = this.getPlayerBySocket(room, socketId);
    if (!player) return null;

    player.connected = false;
    player.socketId = null;
    player.disconnectedAt = Date.now();

    // Remove from grace timer map if any, then start fresh 2-min countdown
    this._clearTimer(player.id);
    const timer = setTimeout(() => {
      this.disconnectTimers.delete(player.id);
      const outcome = this.handleDisconnectTimeout(player.id);
      if (typeof onTimeout === 'function' && outcome) onTimeout(outcome);
    }, this.reconnectGraceMs);
    if (timer.unref) timer.unref();
    this.disconnectTimers.set(player.id, timer);

    return { code, room, player, graceMs: this.reconnectGraceMs };
  }

  handleDisconnectTimeout(playerId) {
    const code = this.playerToRoom.get(playerId);
    if (!code) return null;
    const room = this.rooms.get(code);
    if (!room) {
      this.playerToRoom.delete(playerId);
      return null;
    }
    const player = this.getPlayerById(room, playerId);
    if (!player || player.connected) return null;

    // Waiting room or round over -> remove player cleanly
    if (room.status !== 'playing' || !room.gameState) {
      return { ...this.leaveRoom(null, playerId), autoAction: 'removed' };
    }

    const gs = room.gameState;
    const engine = getGameEngine(room.gameId);
    let autoAction = 'none';

    if (room.gameId === 'indian_rummy' && gs.phase !== 'round_over') {
      if (!gs.dropped[playerId]) {
        const cur = gs.players[gs.currentTurnIndex];
        if (cur && cur.id === playerId) {
          const res = engine.handleAction(gs, playerId, { type: 'drop' });
          if (res.ok) room.gameState = res.state;
        } else {
          // Off-turn timeout: mark dropped (40 pts) & check if only 1 player remains
          gs.dropped[playerId] = true;
          gs.roundScores[playerId] = 40;
          gs.lastAction = { playerId, type: 'drop', penalty: 40, reason: 'timeout' };
          const remaining = gs.players.filter((p) => !gs.dropped[p.id]);
          if (remaining.length === 1) {
            const bustScore = 250;
            gs.totalScores[playerId] = (gs.totalScores[playerId] || 0) + 40;
            gs.winnerId = remaining[0].id;
            gs.phase = gs.totalScores[playerId] >= bustScore ? 'match_over' : 'round_over';
            gs.bustedPlayerIds = gs.totalScores[playerId] >= bustScore ? [playerId] : [];
            gs.matchWinnerId = gs.totalScores[playerId] >= bustScore ? remaining[0].id : null;
            gs.declarationInfo = {
              winnerId: remaining[0].id,
              reason: 'timeout_win',
              revealedHands: { ...gs.hands },
            };
          }
        }
        autoAction = 'auto_drop';
      }
    } else if (room.gameId === 'gin_rummy' && gs.phase !== 'round_over' && gs.phase !== 'match_over') {
      const cur = gs.players[gs.currentTurnIndex];
      if (cur && cur.id === playerId) {
        if (gs.phase === 'first_pass') {
          const res = engine.handleAction(gs, playerId, { type: 'pass' });
          if (res.ok) room.gameState = res.state;
          autoAction = 'auto_pass';
        } else if (gs.phase === 'draw') {
          const drawRes = engine.handleAction(gs, playerId, { type: 'draw_closed' });
          if (drawRes.ok && drawRes.state.phase === 'discard') {
            const hand = drawRes.state.hands[playerId] || [];
            if (hand.length > 0) {
              const disc = engine.handleAction(drawRes.state, playerId, {
                type: 'discard',
                cardId: hand[hand.length - 1].id,
              });
              if (disc.ok) room.gameState = disc.state;
            }
          }
          autoAction = 'auto_pass';
        } else if (gs.phase === 'discard') {
          const hand = gs.hands[playerId] || [];
          if (hand.length > 0) {
            const disc = engine.handleAction(gs, playerId, {
              type: 'discard',
              cardId: hand[hand.length - 1].id,
            });
            if (disc.ok) room.gameState = disc.state;
          }
          autoAction = 'auto_pass';
        }
      }
    } else if (room.gameId === 'hazari' && gs.phase === 'arrange' && !gs.arranged[playerId]) {
      const res = engine.handleAction(gs, playerId, { type: 'auto_arrange' });
      if (res.ok) room.gameState = res.state;
      autoAction = 'auto_arrange';
    } else if (room.gameId === 'twenty_nine' && gs.phase !== 'round_over') {
      const cur = gs.players[gs.currentTurnIndex];
      if (cur && cur.id === playerId) {
        if (gs.phase === 'bidding') {
          const res = engine.handleAction(gs, playerId, { type: 'pass' });
          if (res.ok) room.gameState = res.state;
          autoAction = 'auto_pass';
        } else if (gs.phase === 'trump_select') {
          const res = engine.handleAction(gs, playerId, { type: 'select_trump', suit: 'S' });
          if (res.ok) room.gameState = res.state;
          autoAction = 'auto_trump';
        } else if (gs.phase === 'playing') {
          const hand = gs.hands[playerId] || [];
          const leadSuit = gs.trick.length > 0 ? gs.trick[0].card.suit : null;
          const legal = leadSuit
            ? hand.find((c) => c.suit === leadSuit) || hand[0]
            : hand[0];
          if (legal) {
            const res = engine.handleAction(gs, playerId, { type: 'play_card', cardId: legal.id });
            if (res.ok) room.gameState = res.state;
            autoAction = 'auto_play';
          }
        }
      }
    }

    // Drop voice peer if still disconnected after timeout
    room.voicePeers.delete(playerId);

    // If ALL players are disconnected, clean up the room
    const anyConnected = room.players.some((p) => p.connected);
    if (!anyConnected) {
      for (const p of room.players) {
        this._clearTimer(p.id);
        this.playerToRoom.delete(p.id);
      }
      this.rooms.delete(code);
      return { code, deleted: true, room: null, playerId, autoAction };
    }

    return { code, deleted: false, room, playerId, autoAction };
  }

  enqueueQuickMatch({ gameId, socketId, playerId, playerName }) {
    const engine = getGameEngine(gameId);
    if (!engine) return { ok: false, error: `Unsupported game: ${gameId}` };

    const pid = playerId || socketId;
    this.removeFromQueues(socketId);
    this.leaveRoom(socketId, pid);

    if (!this.quickMatchQueues.has(gameId)) {
      this.quickMatchQueues.set(gameId, []);
    }
    const queue = this.quickMatchQueues.get(gameId);
    queue.push({ socketId, playerId: pid, name: (playerName || 'Player').trim() || 'Player' });

    if (queue.length >= engine.minPlayers) {
      const batchSize = Math.min(engine.maxPlayers, queue.length);
      const matched = queue.splice(0, batchSize);
      const created = this.createRoom({
        gameId,
        hostSocketId: matched[0].socketId,
        hostPlayerId: matched[0].playerId,
        hostName: matched[0].name,
        isPrivate: false,
      });
      if (!created.ok) return created;
      for (let i = 1; i < matched.length; i += 1) {
        this.joinRoom({
          code: created.room.code,
          socketId: matched[i].socketId,
          playerId: matched[i].playerId,
          playerName: matched[i].name,
        });
      }
      return { ok: true, matched: true, room: created.room };
    }

    return { ok: true, matched: false, queueSize: queue.length, needed: engine.minPlayers };
  }

  removeFromQueues(socketId) {
    for (const [gameId, queue] of this.quickMatchQueues.entries()) {
      const filtered = queue.filter((q) => q.socketId !== socketId);
      this.quickMatchQueues.set(gameId, filtered);
    }
  }

  leaveRoom(socketId, playerId) {
    if (socketId) this.removeFromQueues(socketId);
    const code =
      (socketId && this.socketToRoom.get(socketId)) ||
      (playerId && this.playerToRoom.get(playerId));
    if (!code) return null;

    const room = this.rooms.get(code);
    if (!room) {
      if (socketId) this.socketToRoom.delete(socketId);
      if (playerId) this.playerToRoom.delete(playerId);
      return null;
    }

    const player =
      (playerId && this.getPlayerById(room, playerId)) ||
      (socketId && this.getPlayerBySocket(room, socketId));
    if (!player) return null;

    this._clearTimer(player.id);
    if (player.socketId) this.socketToRoom.delete(player.socketId);
    if (socketId) this.socketToRoom.delete(socketId);
    this.playerToRoom.delete(player.id);

    room.voicePeers.delete(player.id);
    room.players = room.players.filter((p) => p.id !== player.id);

    if (room.players.length === 0) {
      this.rooms.delete(code);
      return { code, deleted: true, room: null, playerId: player.id };
    }

    if (room.hostId === player.id) {
      room.hostId = room.players[0].id;
    }

    const engine = getGameEngine(room.gameId);
    if (room.status === 'playing' && room.players.length < engine.minPlayers) {
      room.status = 'waiting';
      room.gameState = null;
    }

    return { code, deleted: false, room, playerId: player.id };
  }

  getRoomBySocket(socketId) {
    const code = this.socketToRoom.get(socketId);
    if (!code) return null;
    return this.rooms.get(code) || null;
  }

  getRoomByPlayerId(playerId) {
    const code = this.playerToRoom.get(playerId);
    if (!code) return null;
    return this.rooms.get(code) || null;
  }

  startGame(socketId) {
    const room = this.getRoomBySocket(socketId);
    if (!room) return { ok: false, error: 'Not in a room' };
    const player = this.getPlayerBySocket(room, socketId);
    if (!player || room.hostId !== player.id) {
      return { ok: false, error: 'Only host can start the game' };
    }

    const engine = getGameEngine(room.gameId);
    if (room.players.length < engine.minPlayers) {
      return { ok: false, error: `Need at least ${engine.minPlayers} players` };
    }

    room.gameState = engine.createInitialState(room.players);
    room.status = 'playing';
    return { ok: true, room };
  }

  handleGameAction(socketId, action) {
    const room = this.getRoomBySocket(socketId);
    if (!room) return { ok: false, error: 'Not in a room' };
    if (room.status !== 'playing' || !room.gameState) {
      return { ok: false, error: 'Game is not active' };
    }

    const player = this.getPlayerBySocket(room, socketId);
    if (!player) return { ok: false, error: 'Not seated in room' };

    const engine = getGameEngine(room.gameId);
    const result = engine.handleAction(room.gameState, player.id, action);
    if (!result.ok) return result;
    room.gameState = result.state;
    return { ok: true, room, silent: Boolean(result.silent) };
  }

  addChatMessage(socketId, { text, isQuickChat = false }) {
    const room = this.getRoomBySocket(socketId);
    if (!room) return null;
    const player = this.getPlayerBySocket(room, socketId);
    if (!player) return null;

    const clean = String(text || '').trim().slice(0, 300);
    if (!clean) return null;

    const message = {
      id: `${Date.now()}_${crypto.randomInt(10000)}`,
      senderId: player.id,
      senderName: player.name,
      text: clean,
      isQuickChat: Boolean(isQuickChat),
      timestamp: Date.now(),
    };
    room.chat.push(message);
    if (room.chat.length > MAX_CHAT_HISTORY) {
      room.chat.shift();
    }
    return { room, message };
  }

  getPublicRoomState(room) {
    const engine = getGameEngine(room.gameId);
    return {
      code: room.code,
      gameId: room.gameId,
      isPrivate: room.isPrivate,
      hostId: room.hostId,
      status: room.status,
      minPlayers: engine.minPlayers,
      maxPlayers: engine.maxPlayers,
      reconnectGraceSec: Math.round(this.reconnectGraceMs / 1000),
      players: room.players.map((p) => ({
        id: p.id,
        name: p.name,
        isHost: p.id === room.hostId,
        connected: p.connected !== false,
        disconnectedAt: p.disconnectedAt || null,
        inVoice: room.voicePeers.has(p.id),
        muted: room.voicePeers.get(p.id)?.muted ?? false,
        speaking: room.voicePeers.get(p.id)?.speaking ?? false,
      })),
      chat: room.chat,
    };
  }

  getGameViewForPlayer(room, playerId) {
    if (!room.gameState) return null;
    const engine = getGameEngine(room.gameId);
    return engine.getClientView(room.gameState, playerId);
  }
}

module.exports = RoomManager;
