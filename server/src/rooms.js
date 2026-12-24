const crypto = require('crypto');
const { MAX_CHAT_HISTORY, ROOM_CODE_LENGTH } = require('./config');
const { getGameEngine } = require('./games');

const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

class RoomManager {
  constructor() {
    this.rooms = new Map(); // code -> room
    this.socketToRoom = new Map(); // socketId -> code
    this.quickMatchQueues = new Map(); // gameId -> Array<{ socketId, name }>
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

  createRoom({ gameId, hostSocketId, hostName, isPrivate = true }) {
    const engine = getGameEngine(gameId);
    if (!engine) return { ok: false, error: `Unsupported game: ${gameId}` };

    this.leaveRoom(hostSocketId);
    const code = this.generateRoomCode();
    const room = {
      code,
      gameId,
      isPrivate,
      hostId: hostSocketId,
      players: [{ id: hostSocketId, name: hostName.trim() || 'Player 1', connected: true }],
      chat: [],
      voicePeers: new Map(), // socketId -> { muted: boolean, speaking: boolean }
      gameState: null,
      status: 'waiting', // waiting | playing
      createdAt: Date.now(),
    };
    this.rooms.set(code, room);
    this.socketToRoom.set(hostSocketId, code);
    return { ok: true, room };
  }

  joinRoom({ code, socketId, playerName }) {
    const normalized = String(code || '').trim().toUpperCase();
    const room = this.rooms.get(normalized);
    if (!room) return { ok: false, error: 'Room not found' };

    const engine = getGameEngine(room.gameId);
    if (room.players.some((p) => p.id === socketId)) {
      return { ok: true, room };
    }
    if (room.status === 'playing') {
      return { ok: false, error: 'Game has already started' };
    }
    if (room.players.length >= engine.maxPlayers) {
      return { ok: false, error: 'Room is full' };
    }

    this.leaveRoom(socketId);
    room.players.push({
      id: socketId,
      name: playerName.trim() || `Player ${room.players.length + 1}`,
      connected: true,
    });
    this.socketToRoom.set(socketId, normalized);
    return { ok: true, room };
  }

  enqueueQuickMatch({ gameId, socketId, playerName }) {
    const engine = getGameEngine(gameId);
    if (!engine) return { ok: false, error: `Unsupported game: ${gameId}` };

    this.removeFromQueues(socketId);
    this.leaveRoom(socketId);

    if (!this.quickMatchQueues.has(gameId)) {
      this.quickMatchQueues.set(gameId, []);
    }
    const queue = this.quickMatchQueues.get(gameId);
    queue.push({ socketId, name: playerName.trim() || 'Player' });

    if (queue.length >= engine.minPlayers) {
      const batchSize = Math.min(engine.maxPlayers, queue.length);
      const matched = queue.splice(0, batchSize);
      const created = this.createRoom({
        gameId,
        hostSocketId: matched[0].socketId,
        hostName: matched[0].name,
        isPrivate: false,
      });
      if (!created.ok) return created;
      for (let i = 1; i < matched.length; i += 1) {
        this.joinRoom({
          code: created.room.code,
          socketId: matched[i].socketId,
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

  leaveRoom(socketId) {
    this.removeFromQueues(socketId);
    const code = this.socketToRoom.get(socketId);
    if (!code) return null;

    this.socketToRoom.delete(socketId);
    const room = this.rooms.get(code);
    if (!room) return null;

    room.voicePeers.delete(socketId);
    room.players = room.players.filter((p) => p.id !== socketId);

    if (room.players.length === 0) {
      this.rooms.delete(code);
      return { code, deleted: true, room: null };
    }

    if (room.hostId === socketId) {
      room.hostId = room.players[0].id;
    }

    // If a game is in progress and drops below minPlayers, reset to waiting room
    const engine = getGameEngine(room.gameId);
    if (room.status === 'playing' && room.players.length < engine.minPlayers) {
      room.status = 'waiting';
      room.gameState = null;
    }

    return { code, deleted: false, room };
  }

  getRoomBySocket(socketId) {
    const code = this.socketToRoom.get(socketId);
    if (!code) return null;
    return this.rooms.get(code) || null;
  }

  startGame(socketId) {
    const room = this.getRoomBySocket(socketId);
    if (!room) return { ok: false, error: 'Not in a room' };
    if (room.hostId !== socketId) return { ok: false, error: 'Only host can start the game' };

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

    const engine = getGameEngine(room.gameId);
    const result = engine.handleAction(room.gameState, socketId, action);
    if (!result.ok) return result;
    room.gameState = result.state;
    return { ok: true, room };
  }

  addChatMessage(socketId, { text, isQuickChat = false }) {
    const room = this.getRoomBySocket(socketId);
    if (!room) return null;
    const player = room.players.find((p) => p.id === socketId);
    if (!player) return null;

    const clean = String(text || '').trim().slice(0, 300);
    if (!clean) return null;

    const message = {
      id: `${Date.now()}_${crypto.randomInt(10000)}`,
      senderId: socketId,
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
      players: room.players.map((p) => ({
        id: p.id,
        name: p.name,
        isHost: p.id === room.hostId,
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
