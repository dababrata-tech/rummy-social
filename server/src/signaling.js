const { ICE_SERVERS } = require('./config');

function registerVoiceSignaling(io, socket, roomManager) {
  function broadcastVoiceState(room) {
    io.to(room.code).emit('room:updated', roomManager.getPublicRoomState(room));
  }

  socket.on('voice:join', (ack) => {
    const room = roomManager.getRoomBySocket(socket.id);
    if (!room) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not in a room' });
      return;
    }

    const existingPeers = Array.from(room.voicePeers.keys()).filter((id) => id !== socket.id);
    room.voicePeers.set(socket.id, { muted: false, speaking: false });

    socket.to(room.code).emit('voice:peer-joined', { peerId: socket.id });
    broadcastVoiceState(room);

    if (typeof ack === 'function') {
      ack({ ok: true, peers: existingPeers, iceServers: ICE_SERVERS });
    }
  });

  socket.on('voice:leave', () => {
    const room = roomManager.getRoomBySocket(socket.id);
    if (!room) return;
    room.voicePeers.delete(socket.id);
    socket.to(room.code).emit('voice:peer-left', { peerId: socket.id });
    broadcastVoiceState(room);
  });

  socket.on('voice:offer', ({ to, sdp }) => {
    if (!to || !sdp) return;
    io.to(to).emit('voice:offer', { from: socket.id, sdp });
  });

  socket.on('voice:answer', ({ to, sdp }) => {
    if (!to || !sdp) return;
    io.to(to).emit('voice:answer', { from: socket.id, sdp });
  });

  socket.on('voice:ice-candidate', ({ to, candidate }) => {
    if (!to || !candidate) return;
    io.to(to).emit('voice:ice-candidate', { from: socket.id, candidate });
  });

  socket.on('voice:mute', ({ muted }) => {
    const room = roomManager.getRoomBySocket(socket.id);
    if (!room || !room.voicePeers.has(socket.id)) return;
    const state = room.voicePeers.get(socket.id);
    state.muted = Boolean(muted);
    if (state.muted) state.speaking = false;
    broadcastVoiceState(room);
  });

  socket.on('voice:speaking', ({ speaking }) => {
    const room = roomManager.getRoomBySocket(socket.id);
    if (!room || !room.voicePeers.has(socket.id)) return;
    const state = room.voicePeers.get(socket.id);
    state.speaking = !state.muted && Boolean(speaking);
    io.to(room.code).emit('voice:speaking-updated', {
      peerId: socket.id,
      speaking: state.speaking,
    });
  });
}

module.exports = { registerVoiceSignaling };
