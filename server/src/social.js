function registerSocialHandlers(io, socket, store, roomManager, presence) {
  function getUserId() {
    return socket.data.userId || null;
  }

  function buildFriendPayload(friendId) {
    const user = store.sanitizeUser(store.findById(friendId));
    if (!user) return null;
    const socketIds = presence.get(friendId);
    let status = 'offline';
    let currentGameId = null;
    let currentRoomCode = null;
    if (socketIds && socketIds.size > 0) {
      status = 'online';
      for (const sid of socketIds) {
        const room = roomManager.getRoomBySocket(sid);
        if (room) {
          status = room.status === 'playing' ? 'playing' : 'in_room';
          currentGameId = room.gameId;
          currentRoomCode = room.code;
          break;
        }
      }
    }
    return { ...user, status, currentGameId, currentRoomCode };
  }

  function emitFriendsListTo(userId) {
    const sids = presence.get(userId);
    if (!sids || sids.size === 0) return;
    const friends = store
      .getFriendIds(userId)
      .map(buildFriendPayload)
      .filter(Boolean)
      .sort((a, b) => {
        const order = { online: 0, in_room: 1, playing: 2, offline: 3 };
        return order[a.status] - order[b.status];
      });
    const requests = store.getPendingRequests(userId);
    for (const sid of sids) {
      io.to(sid).emit('social:updated', { friends, requests });
    }
  }

  function notifyFriendsPresence(userId) {
    for (const fid of store.getFriendIds(userId)) {
      emitFriendsListTo(fid);
    }
  }

  function emitToUser(userId, event, payload) {
    const sids = presence.get(userId);
    if (!sids) return false;
    for (const sid of sids) {
      io.to(sid).emit(event, payload);
    }
    return sids.size > 0;
  }

  socket.on('social:sync', (ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    emitFriendsListTo(uid);
    if (typeof ack === 'function') ack({ ok: true });
  });

  socket.on('social:search', ({ query } = {}, ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    const friendSet = new Set(store.getFriendIds(uid));
    const pending = store.getPendingRequests(uid);
    const outgoingSet = new Set(pending.outgoing.map((r) => r.to?.id));
    const incomingMap = new Map(pending.incoming.map((r) => [r.from?.id, r.id]));

    const results = store.searchUsers(query, uid).map((u) => ({
      ...u,
      isFriend: friendSet.has(u.id),
      requestSent: outgoingSet.has(u.id),
      incomingRequestId: incomingMap.get(u.id) || null,
      online: presence.has(u.id) && presence.get(u.id).size > 0,
    }));

    if (typeof ack === 'function') ack({ ok: true, results });
  });

  socket.on('social:request', ({ toUserId } = {}, ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    const res = store.sendFriendRequest(uid, toUserId);
    if (res.ok) {
      emitFriendsListTo(uid);
      emitFriendsListTo(toUserId);
    }
    if (typeof ack === 'function') ack(res);
  });

  socket.on('social:respond', ({ requestId, accept } = {}, ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    const res = store.respondFriendRequest(uid, requestId, Boolean(accept));
    if (res.ok) {
      emitFriendsListTo(uid);
      emitFriendsListTo(res.request.fromId);
    }
    if (typeof ack === 'function') ack(res);
  });

  socket.on('social:remove', ({ friendId } = {}, ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    const res = store.removeFriend(uid, friendId);
    if (res.ok) {
      emitFriendsListTo(uid);
      emitFriendsListTo(friendId);
    }
    if (typeof ack === 'function') ack(res);
  });

  socket.on('social:invite', ({ friendId, roomCode } = {}, ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    const room = roomCode ? roomManager.rooms.get(String(roomCode).toUpperCase()) : roomManager.getRoomBySocket(socket.id);
    if (!room) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Create or join a room first' });
      return;
    }
    const fromUser = store.sanitizeUser(store.findById(uid));
    const delivered = emitToUser(friendId, 'social:invited', {
      from: fromUser,
      roomCode: room.code,
      gameId: room.gameId,
      timestamp: Date.now(),
    });
    if (typeof ack === 'function') {
      ack(delivered ? { ok: true } : { ok: false, error: 'Friend is offline' });
    }
  });

  socket.on('dm:history', ({ friendId } = {}, ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    const messages = store.getDirectMessages(uid, friendId);
    if (typeof ack === 'function') ack({ ok: true, messages });
  });

  socket.on('dm:send', ({ toUserId, text } = {}, ack) => {
    const uid = getUserId();
    if (!uid) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
      return;
    }
    if (!store.areFriends(uid, toUserId)) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Add as friend to chat' });
      return;
    }
    const msg = store.addDirectMessage(uid, toUserId, text);
    if (!msg) {
      if (typeof ack === 'function') ack({ ok: false, error: 'Empty message' });
      return;
    }
    emitToUser(uid, 'dm:message', msg);
    emitToUser(toUserId, 'dm:message', msg);
    if (typeof ack === 'function') ack({ ok: true, message: msg });
  });

  return { emitFriendsListTo, notifyFriendsPresence };
}

module.exports = { registerSocialHandlers };
