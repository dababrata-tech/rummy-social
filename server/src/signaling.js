const { ICE_SERVERS, TURN_ENABLED } = require('./config');

function extractAck(payloadOrAck, maybeAck) {
  if (typeof payloadOrAck === 'function') return payloadOrAck;
  if (typeof maybeAck === 'function') return maybeAck;
  return null;
}

function registerVoiceSignaling(io, socket, roomManager) {
  function broadcastVoiceState(room) {
    io.to(room.code).emit('room:updated', roomManager.getPublicRoomState(room));
  }

  function resolveTargetSocket(room, targetId) {
    if (!room || !targetId) return null;
    const byId = roomManager.getPlayerById(room, targetId);
    if (byId && byId.socketId) return byId.socketId;
    const bySocket = roomManager.getPlayerBySocket(room, targetId);
    if (bySocket && bySocket.socketId) return bySocket.socketId;
    return targetId;
  }

  socket.on('voice:join', (payloadOrAck, maybeAck) => {
    const ack = extractAck(payloadOrAck, maybeAck);
    const room = roomManager.getRoomBySocket(socket.id);
    const player = roomManager.getPlayerBySocket(room, socket.id);
    if (!room || !player) {
      if (ack) ack({ ok: false, error: 'Not in a room' });
      return;
    }

    const existingPeers = Array.from(room.voicePeers.keys()).filter((id) => id !== player.id);
    room.voicePeers.set(player.id, { muted: false, speaking: false });

    socket.to(room.code).emit('voice:peer-joined', { peerId: player.id });
    broadcastVoiceState(room);

    if (ack) {
      ack({
        ok: true,
        selfPeerId: player.id,
        peers: existingPeers,
        iceServers: ICE_SERVERS,
        turnEnabled: TURN_ENABLED,
      });
    }
  });

  socket.on('voice:leave', () => {
    const room = roomManager.getRoomBySocket(socket.id);
    const player = roomManager.getPlayerBySocket(room, socket.id);
    if (!room || !player) return;
    room.voicePeers.delete(player.id);
    socket.to(room.code).emit('voice:peer-left', { peerId: player.id });
    broadcastVoiceState(room);
  });

  socket.on('voice:offer', ({ to, sdp } = {}) => {
    const room = roomManager.getRoomBySocket(socket.id);
    const fromPlayer = roomManager.getPlayerBySocket(room, socket.id);
    const targetSocket = resolveTargetSocket(room, to);
    if (!fromPlayer || !targetSocket || !sdp) return;
    io.to(targetSocket).emit('voice:offer', { from: fromPlayer.id, sdp });
  });

  socket.on('voice:answer', ({ to, sdp } = {}) => {
    const room = roomManager.getRoomBySocket(socket.id);
    const fromPlayer = roomManager.getPlayerBySocket(room, socket.id);
    const targetSocket = resolveTargetSocket(room, to);
    if (!fromPlayer || !targetSocket || !sdp) return;
    io.to(targetSocket).emit('voice:answer', { from: fromPlayer.id, sdp });
  });

  socket.on('voice:ice-candidate', ({ to, candidate } = {}) => {
    const room = roomManager.getRoomBySocket(socket.id);
    const fromPlayer = roomManager.getPlayerBySocket(room, socket.id);
    const targetSocket = resolveTargetSocket(room, to);
    if (!fromPlayer || !targetSocket || !candidate) return;
    io.to(targetSocket).emit('voice:ice-candidate', { from: fromPlayer.id, candidate });
  });

  socket.on('voice:mute', ({ muted } = {}) => {
    const room = roomManager.getRoomBySocket(socket.id);
    const player = roomManager.getPlayerBySocket(room, socket.id);
    if (!room || !player || !room.voicePeers.has(player.id)) return;
    const state = room.voicePeers.get(player.id);
    state.muted = Boolean(muted);
    if (state.muted) state.speaking = false;
    broadcastVoiceState(room);
  });

  socket.on('voice:speaking', ({ speaking } = {}) => {
    const room = roomManager.getRoomBySocket(socket.id);
    const player = roomManager.getPlayerBySocket(room, socket.id);
    if (!room || !player || !room.voicePeers.has(player.id)) return;
    const state = room.voicePeers.get(player.id);
    state.speaking = !state.muted && Boolean(speaking);
    io.to(room.code).emit('voice:speaking-updated', {
      peerId: player.id,
      speaking: state.speaking,
    });
  });
}

module.exports = { registerVoiceSignaling };
