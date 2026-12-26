function registerSocialHandlers(io, socket, store, roomManager, presence) {
  function getUserId() {
    return socket.data.userId || null;
  }

  async function buildFriendPayload(friendId) {
    const rawUser = await store.findById(friendId);
    const user = store.sanitizeUser(rawUser);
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

  async function emitFriendsListTo(userId) {
    const sids = presence.get(userId);
    if (!sids || sids.size === 0) return;
    const friendIds = await store.getFriendIds(userId);
    const rawFriends = await Promise.all(friendIds.map(buildFriendPayload));
    const friends = rawFriends
      .filter(Boolean)
      .sort((a, b) => {
        const order = { online: 0, in_room: 1, playing: 2, offline: 3 };
        return order[a.status] - order[b.status];
      });
    const requests = await store.getPendingRequests(userId);
    for (const sid of sids) {
      io.to(sid).emit('social:updated', { friends, requests });
    }
  }

  async function notifyFriendsPresence(userId) {
    const friendIds = await store.getFriendIds(userId);
    await Promise.all(friendIds.map((fid) => emitFriendsListTo(fid)));
  }

  function emitToUser(userId, event, payload) {
    const sids = presence.get(userId);
    if (!sids) return false;
    for (const sid of sids) {
      io.to(sid).emit(event, payload);
    }
    return sids.size > 0;
  }

  socket.on('social:sync', async (payloadOrAck, maybeAck) => {
    const ack = typeof payloadOrAck === 'function' ? payloadOrAck : maybeAck;
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      await emitFriendsListTo(uid);
      if (typeof ack === 'function') ack({ ok: true });
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('social:online-players', async (payloadOrAck, maybeAck) => {
    const ack = typeof payloadOrAck === 'function' ? payloadOrAck : maybeAck;
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      const [friendIds, pending] = await Promise.all([
        store.getFriendIds(uid),
        store.getPendingRequests(uid),
      ]);
      const friendSet = new Set(friendIds);
      const outgoingSet = new Set(pending.outgoing.map((r) => r.to?.id));

      const onlineUserIds = Array.from(presence.entries())
        .filter(([id, sids]) => id !== uid && sids && sids.size > 0)
        .map(([id]) => id);

      const payloads = (await Promise.all(onlineUserIds.map(buildFriendPayload))).filter(Boolean);
      const friends = [];
      const others = [];
      for (const p of payloads) {
        if (friendSet.has(p.id)) {
          friends.push({ ...p, isFriend: true, requestSent: false });
        } else {
          others.push({ ...p, isFriend: false, requestSent: outgoingSet.has(p.id) });
        }
      }

      if (typeof ack === 'function') ack({ ok: true, friends, others });
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('social:search', async ({ query } = {}, ack) => {
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      const [friendIds, pending, rawResults] = await Promise.all([
        store.getFriendIds(uid),
        store.getPendingRequests(uid),
        store.searchUsers(query, uid),
      ]);
      const friendSet = new Set(friendIds);
      const outgoingSet = new Set(pending.outgoing.map((r) => r.to?.id));
      const incomingMap = new Map(pending.incoming.map((r) => [r.from?.id, r.id]));

      const results = rawResults.map((u) => ({
        ...u,
        isFriend: friendSet.has(u.id),
        requestSent: outgoingSet.has(u.id),
        incomingRequestId: incomingMap.get(u.id) || null,
        online: presence.has(u.id) && presence.get(u.id).size > 0,
      }));

      if (typeof ack === 'function') ack({ ok: true, results });
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('social:request', async ({ toUserId } = {}, ack) => {
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      const res = await store.sendFriendRequest(uid, toUserId);
      if (res.ok) {
        await Promise.all([emitFriendsListTo(uid), emitFriendsListTo(toUserId)]);
      }
      if (typeof ack === 'function') ack(res);
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('social:respond', async ({ requestId, accept } = {}, ack) => {
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      const res = await store.respondFriendRequest(uid, requestId, Boolean(accept));
      if (res.ok) {
        await Promise.all([emitFriendsListTo(uid), emitFriendsListTo(res.request.fromId)]);
      }
      if (typeof ack === 'function') ack(res);
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('social:remove', async ({ friendId } = {}, ack) => {
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      const res = await store.removeFriend(uid, friendId);
      if (res.ok) {
        await Promise.all([emitFriendsListTo(uid), emitFriendsListTo(friendId)]);
      }
      if (typeof ack === 'function') ack(res);
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('social:invite', async ({ friendId, roomCode } = {}, ack) => {
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      const room = roomCode
        ? roomManager.rooms.get(String(roomCode).toUpperCase())
        : roomManager.getRoomBySocket(socket.id);
      if (!room) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Create or join a room first' });
        return;
      }
      const fromUser = store.sanitizeUser(await store.findById(uid));
      const delivered = emitToUser(friendId, 'social:invited', {
        from: fromUser,
        roomCode: room.code,
        gameId: room.gameId,
        timestamp: Date.now(),
      });
      if (typeof ack === 'function') {
        ack(delivered ? { ok: true } : { ok: false, error: 'Friend is offline' });
      }
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('dm:history', async ({ friendId } = {}, ack) => {
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      const messages = await store.getDirectMessages(uid, friendId);
      if (typeof ack === 'function') ack({ ok: true, messages });
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  socket.on('dm:send', async ({ toUserId, text } = {}, ack) => {
    try {
      const uid = getUserId();
      if (!uid) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Not authenticated' });
        return;
      }
      if (!(await store.areFriends(uid, toUserId))) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Add as friend to chat' });
        return;
      }
      const msg = await store.addDirectMessage(uid, toUserId, text);
      if (!msg) {
        if (typeof ack === 'function') ack({ ok: false, error: 'Empty message' });
        return;
      }
      emitToUser(uid, 'dm:message', msg);
      emitToUser(toUserId, 'dm:message', msg);
      if (typeof ack === 'function') ack({ ok: true, message: msg });
    } catch (err) {
      if (typeof ack === 'function') ack({ ok: false, error: err.message });
    }
  });

  return { emitFriendsListTo, notifyFriendsPresence };
}

module.exports = { registerSocialHandlers };
