const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const DEFAULT_DATA_DIR = process.env.DATA_DIR || path.join(__dirname, '..', 'data');
const STORE_FILE = path.join(DEFAULT_DATA_DIR, 'store.json');

const EMPTY_STORE = () => ({
  users: [], // { id, playerTag, username, passwordHash, displayName, avatar, stats, createdAt, lastSeen }
  friendships: [], // { id, userA, userB, createdAt }
  friendRequests: [], // { id, fromId, toId, status, createdAt }
  directMessages: [], // { id, fromId, toId, text, timestamp }
});

class DataStore {
  constructor(filePath = STORE_FILE) {
    this.filePath = filePath;
    this.data = EMPTY_STORE();
    this._load();
  }

  _load() {
    try {
      const dir = path.dirname(this.filePath);
      if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
      if (fs.existsSync(this.filePath)) {
        const raw = fs.readFileSync(this.filePath, 'utf8');
        const parsed = JSON.parse(raw);
        this.data = { ...EMPTY_STORE(), ...parsed };
      } else {
        this._save();
      }
    } catch (err) {
      console.error('DataStore load error, starting fresh:', err.message);
      this.data = EMPTY_STORE();
    }
  }

  _save() {
    const dir = path.dirname(this.filePath);
    if (!fs.existsSync(dir)) fs.mkdirSync(dir, { recursive: true });
    const tmp = `${this.filePath}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(this.data, null, 2), 'utf8');
    fs.renameSync(tmp, this.filePath);
  }

  _generateTag() {
    let tag = '';
    do {
      tag = `RM-${crypto.randomInt(100000, 999999)}`;
    } while (this.data.users.some((u) => u.playerTag === tag));
    return tag;
  }

  sanitizeUser(user) {
    if (!user) return null;
    return {
      id: user.id,
      playerTag: user.playerTag,
      username: user.username,
      displayName: user.displayName,
      avatar: user.avatar,
      stats: {
        gamesPlayed: user.stats?.gamesPlayed || 0,
        gamesWon: user.stats?.gamesWon || 0,
        totalPoints: user.stats?.totalPoints || 0,
      },
      lastSeen: user.lastSeen || user.createdAt,
    };
  }

  findByUsername(username) {
    const norm = String(username || '').trim().toLowerCase();
    return this.data.users.find((u) => u.username === norm) || null;
  }

  findById(id) {
    return this.data.users.find((u) => u.id === id) || null;
  }

  createUser({ username, passwordHash, displayName, avatar = '😎' }) {
    const norm = String(username || '').trim().toLowerCase();
    if (!/^[a-z0-9_]{3,20}$/.test(norm)) {
      return { ok: false, error: 'Username must be 3-20 chars (letters, numbers, _)' };
    }
    if (this.findByUsername(norm)) {
      return { ok: false, error: 'Username is already taken' };
    }
    const user = {
      id: crypto.randomUUID(),
      playerTag: this._generateTag(),
      username: norm,
      passwordHash,
      displayName: String(displayName || norm).trim().slice(0, 24) || norm,
      avatar: String(avatar || '😎').slice(0, 8),
      stats: { gamesPlayed: 0, gamesWon: 0, totalPoints: 0 },
      createdAt: Date.now(),
      lastSeen: Date.now(),
    };
    this.data.users.push(user);
    this._save();
    return { ok: true, user };
  }

  updateProfile(userId, { displayName, avatar }) {
    const user = this.findById(userId);
    if (!user) return { ok: false, error: 'User not found' };
    if (displayName !== undefined) {
      const clean = String(displayName).trim().slice(0, 24);
      if (clean.length >= 2) user.displayName = clean;
    }
    if (avatar !== undefined) {
      user.avatar = String(avatar).slice(0, 8);
    }
    this._save();
    return { ok: true, user };
  }

  touchLastSeen(userId) {
    const user = this.findById(userId);
    if (!user) return;
    user.lastSeen = Date.now();
    this._save();
  }

  recordMatchResult(userId, { won = false, points = 0 }) {
    const user = this.findById(userId);
    if (!user) return;
    user.stats.gamesPlayed += 1;
    if (won) user.stats.gamesWon += 1;
    user.stats.totalPoints += Number(points) || 0;
    this._save();
  }

  searchUsers(query, excludeUserId) {
    const q = String(query || '').trim().toLowerCase();
    if (!q) return [];
    return this.data.users
      .filter((u) => {
        if (u.id === excludeUserId) return false;
        return (
          u.username.includes(q) ||
          u.playerTag.toLowerCase().includes(q) ||
          u.displayName.toLowerCase().includes(q)
        );
      })
      .slice(0, 20)
      .map((u) => this.sanitizeUser(u));
  }

  areFriends(a, b) {
    return this.data.friendships.some(
      (f) => (f.userA === a && f.userB === b) || (f.userA === b && f.userB === a)
    );
  }

  getFriendIds(userId) {
    const ids = [];
    for (const f of this.data.friendships) {
      if (f.userA === userId) ids.push(f.userB);
      else if (f.userB === userId) ids.push(f.userA);
    }
    return ids;
  }

  sendFriendRequest(fromId, toId) {
    if (fromId === toId) return { ok: false, error: 'Cannot add yourself' };
    if (!this.findById(toId)) return { ok: false, error: 'Player not found' };
    if (this.areFriends(fromId, toId)) return { ok: false, error: 'Already friends' };

    const existingReverse = this.data.friendRequests.find(
      (r) => r.fromId === toId && r.toId === fromId && r.status === 'pending'
    );
    if (existingReverse) {
      // Auto-accept mutual request
      existingReverse.status = 'accepted';
      this.data.friendships.push({
        id: crypto.randomUUID(),
        userA: fromId,
        userB: toId,
        createdAt: Date.now(),
      });
      this._save();
      return { ok: true, autoAccepted: true, request: existingReverse };
    }

    const dup = this.data.friendRequests.find(
      (r) => r.fromId === fromId && r.toId === toId && r.status === 'pending'
    );
    if (dup) return { ok: false, error: 'Request already sent' };

    const req = {
      id: crypto.randomUUID(),
      fromId,
      toId,
      status: 'pending',
      createdAt: Date.now(),
    };
    this.data.friendRequests.push(req);
    this._save();
    return { ok: true, request: req };
  }

  respondFriendRequest(userId, requestId, accept) {
    const req = this.data.friendRequests.find(
      (r) => r.id === requestId && r.toId === userId && r.status === 'pending'
    );
    if (!req) return { ok: false, error: 'Request not found' };
    req.status = accept ? 'accepted' : 'declined';
    if (accept && !this.areFriends(req.fromId, req.toId)) {
      this.data.friendships.push({
        id: crypto.randomUUID(),
        userA: req.fromId,
        userB: req.toId,
        createdAt: Date.now(),
      });
    }
    this._save();
    return { ok: true, request: req };
  }

  removeFriend(userId, friendId) {
    const before = this.data.friendships.length;
    this.data.friendships = this.data.friendships.filter(
      (f) => !((f.userA === userId && f.userB === friendId) || (f.userA === friendId && f.userB === userId))
    );
    if (this.data.friendships.length === before) {
      return { ok: false, error: 'Friend not found' };
    }
    this._save();
    return { ok: true };
  }

  getPendingRequests(userId) {
    const incoming = this.data.friendRequests
      .filter((r) => r.toId === userId && r.status === 'pending')
      .map((r) => ({ id: r.id, from: this.sanitizeUser(this.findById(r.fromId)), createdAt: r.createdAt }));
    const outgoing = this.data.friendRequests
      .filter((r) => r.fromId === userId && r.status === 'pending')
      .map((r) => ({ id: r.id, to: this.sanitizeUser(this.findById(r.toId)), createdAt: r.createdAt }));
    return { incoming, outgoing };
  }

  addDirectMessage(fromId, toId, text) {
    const clean = String(text || '').trim().slice(0, 400);
    if (!clean) return null;
    const msg = {
      id: `${Date.now()}_${crypto.randomInt(10000)}`,
      fromId,
      toId,
      text: clean,
      timestamp: Date.now(),
    };
    this.data.directMessages.push(msg);
    // Keep last 500 messages globally to keep store lean
    if (this.data.directMessages.length > 500) {
      this.data.directMessages.splice(0, this.data.directMessages.length - 500);
    }
    this._save();
    return msg;
  }

  getDirectMessages(userA, userB) {
    return this.data.directMessages
      .filter(
        (m) => (m.fromId === userA && m.toId === userB) || (m.fromId === userB && m.toId === userA)
      )
      .slice(-60);
  }
}

module.exports = DataStore;
