const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { Pool } = require('pg');

const SCHEMA_PATH = path.join(__dirname, 'schema.sql');

function resolveSsl(connectionString) {
  if (process.env.PG_SSL === 'false') return false;
  if (process.env.PG_SSL === 'true') return { rejectUnauthorized: false };
  const lower = String(connectionString || '').toLowerCase();
  if (lower.includes('localhost') || lower.includes('127.0.0.1') || lower.includes('sslmode=disable')) {
    return false;
  }
  return { rejectUnauthorized: false };
}

function rowToUser(row) {
  if (!row) return null;
  return {
    id: row.id,
    playerTag: row.player_tag,
    username: row.username,
    passwordHash: row.password_hash,
    displayName: row.display_name,
    avatar: row.avatar,
    stats: {
      gamesPlayed: Number(row.games_played) || 0,
      gamesWon: Number(row.games_won) || 0,
      totalPoints: Number(row.total_points) || 0,
    },
    createdAt: Number(row.created_at) || Date.now(),
    lastSeen: Number(row.last_seen) || Date.now(),
  };
}

class PgStore {
  constructor(connectionString, { pool } = {}) {
    this.storageType = 'postgres';
    this.pool =
      pool ||
      new Pool({
        connectionString,
        ssl: resolveSsl(connectionString),
        max: 10,
      });
  }

  async init() {
    const sql = fs.readFileSync(SCHEMA_PATH, 'utf8');
    await this.pool.query(sql);
  }

  async close() {
    await this.pool.end();
  }

  _generateTag() {
    return `RM-${crypto.randomInt(100000, 999999)}`;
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

  async findByUsername(username) {
    const norm = String(username || '').trim().toLowerCase();
    const { rows } = await this.pool.query('SELECT * FROM users WHERE username = $1 LIMIT 1', [norm]);
    return rowToUser(rows[0]);
  }

  async findById(id) {
    const { rows } = await this.pool.query('SELECT * FROM users WHERE id = $1 LIMIT 1', [id]);
    return rowToUser(rows[0]);
  }

  async createUser({ username, passwordHash, displayName, avatar = '😎' }) {
    const norm = String(username || '').trim().toLowerCase();
    if (!/^[a-z0-9_]{3,20}$/.test(norm)) {
      return { ok: false, error: 'Username must be 3-20 chars (letters, numbers, _)' };
    }

    const existing = await this.findByUsername(norm);
    if (existing) return { ok: false, error: 'Username is already taken' };

    const id = crypto.randomUUID();
    const now = Date.now();
    const cleanName = String(displayName || norm).trim().slice(0, 24) || norm;
    const cleanAvatar = String(avatar || '😎').slice(0, 8);

    for (let attempt = 0; attempt < 5; attempt += 1) {
      const playerTag = this._generateTag();
      try {
        const { rows } = await this.pool.query(
          `INSERT INTO users (id, player_tag, username, password_hash, display_name, avatar, created_at, last_seen)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
           RETURNING *`,
          [id, playerTag, norm, passwordHash, cleanName, cleanAvatar, now, now]
        );
        return { ok: true, user: rowToUser(rows[0]) };
      } catch (err) {
        // 23505 = unique_violation
        if (err.code === '23505') {
          if (String(err.constraint || err.detail || '').includes('username')) {
            return { ok: false, error: 'Username is already taken' };
          }
          continue; // retry player_tag collision
        }
        throw err;
      }
    }
    return { ok: false, error: 'Could not generate unique player tag' };
  }

  async updateProfile(userId, { displayName, avatar }) {
    const user = await this.findById(userId);
    if (!user) return { ok: false, error: 'User not found' };

    let nextName = user.displayName;
    if (displayName !== undefined) {
      const clean = String(displayName).trim().slice(0, 24);
      if (clean.length >= 2) nextName = clean;
    }
    const nextAvatar = avatar !== undefined ? String(avatar).slice(0, 8) : user.avatar;

    const { rows } = await this.pool.query(
      'UPDATE users SET display_name = $1, avatar = $2 WHERE id = $3 RETURNING *',
      [nextName, nextAvatar, userId]
    );
    return { ok: true, user: rowToUser(rows[0]) };
  }

  async touchLastSeen(userId) {
    await this.pool.query('UPDATE users SET last_seen = $1 WHERE id = $2', [Date.now(), userId]);
  }

  async recordMatchResult(userId, { won = false, points = 0 }) {
    await this.pool.query(
      `UPDATE users
       SET games_played = games_played + 1,
           games_won = games_won + $1,
           total_points = total_points + $2
       WHERE id = $3`,
      [won ? 1 : 0, Number(points) || 0, userId]
    );
  }

  async searchUsers(query, excludeUserId) {
    const q = String(query || '').trim();
    if (!q) return [];
    const like = `%${q}%`;
    const { rows } = await this.pool.query(
      `SELECT * FROM users
       WHERE id <> $1
         AND (username ILIKE $2 OR player_tag ILIKE $2 OR display_name ILIKE $2)
       ORDER BY display_name ASC
       LIMIT 20`,
      [excludeUserId, like]
    );
    return rows.map((r) => this.sanitizeUser(rowToUser(r)));
  }

  async areFriends(a, b) {
    const { rows } = await this.pool.query(
      `SELECT 1 FROM friendships
       WHERE (user_a = $1 AND user_b = $2) OR (user_a = $2 AND user_b = $1)
       LIMIT 1`,
      [a, b]
    );
    return rows.length > 0;
  }

  async getFriendIds(userId) {
    const { rows } = await this.pool.query(
      'SELECT user_a, user_b FROM friendships WHERE user_a = $1 OR user_b = $1',
      [userId]
    );
    return rows.map((r) => (r.user_a === userId ? r.user_b : r.user_a));
  }

  async sendFriendRequest(fromId, toId) {
    if (fromId === toId) return { ok: false, error: 'Cannot add yourself' };
    const target = await this.findById(toId);
    if (!target) return { ok: false, error: 'Player not found' };
    if (await this.areFriends(fromId, toId)) return { ok: false, error: 'Already friends' };

    const { rows: reverseRows } = await this.pool.query(
      `SELECT * FROM friend_requests
       WHERE from_id = $1 AND to_id = $2 AND status = 'pending'
       LIMIT 1`,
      [toId, fromId]
    );
    if (reverseRows.length > 0) {
      const rev = reverseRows[0];
      await this.pool.query("UPDATE friend_requests SET status = 'accepted' WHERE id = $1", [rev.id]);
      await this.pool.query(
        'INSERT INTO friendships (id, user_a, user_b, created_at) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING',
        [crypto.randomUUID(), fromId, toId, Date.now()]
      );
      return {
        ok: true,
        autoAccepted: true,
        request: { id: rev.id, fromId: rev.from_id, toId: rev.to_id, status: 'accepted', createdAt: Number(rev.created_at) },
      };
    }

    const { rows: dupRows } = await this.pool.query(
      `SELECT id FROM friend_requests
       WHERE from_id = $1 AND to_id = $2 AND status = 'pending'
       LIMIT 1`,
      [fromId, toId]
    );
    if (dupRows.length > 0) return { ok: false, error: 'Request already sent' };

    const id = crypto.randomUUID();
    const createdAt = Date.now();
    await this.pool.query(
      `INSERT INTO friend_requests (id, from_id, to_id, status, created_at)
       VALUES ($1, $2, $3, 'pending', $4)`,
      [id, fromId, toId, createdAt]
    );
    return { ok: true, request: { id, fromId, toId, status: 'pending', createdAt } };
  }

  async respondFriendRequest(userId, requestId, accept) {
    const { rows } = await this.pool.query(
      `SELECT * FROM friend_requests
       WHERE id = $1 AND to_id = $2 AND status = 'pending'
       LIMIT 1`,
      [requestId, userId]
    );
    if (rows.length === 0) return { ok: false, error: 'Request not found' };

    const req = rows[0];
    const nextStatus = accept ? 'accepted' : 'declined';
    await this.pool.query('UPDATE friend_requests SET status = $1 WHERE id = $2', [nextStatus, req.id]);

    if (accept && !(await this.areFriends(req.from_id, req.to_id))) {
      await this.pool.query(
        'INSERT INTO friendships (id, user_a, user_b, created_at) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING',
        [crypto.randomUUID(), req.from_id, req.to_id, Date.now()]
      );
    }

    return {
      ok: true,
      request: {
        id: req.id,
        fromId: req.from_id,
        toId: req.to_id,
        status: nextStatus,
        createdAt: Number(req.created_at),
      },
    };
  }

  async removeFriend(userId, friendId) {
    const res = await this.pool.query(
      `DELETE FROM friendships
       WHERE (user_a = $1 AND user_b = $2) OR (user_a = $2 AND user_b = $1)`,
      [userId, friendId]
    );
    if (res.rowCount === 0) return { ok: false, error: 'Friend not found' };
    return { ok: true };
  }

  async getPendingRequests(userId) {
    const { rows: incomingRows } = await this.pool.query(
      `SELECT fr.id AS req_id, fr.created_at AS req_created_at, u.*
       FROM friend_requests fr
       JOIN users u ON u.id = fr.from_id
       WHERE fr.to_id = $1 AND fr.status = 'pending'
       ORDER BY fr.created_at DESC`,
      [userId]
    );
    const { rows: outgoingRows } = await this.pool.query(
      `SELECT fr.id AS req_id, fr.created_at AS req_created_at, u.*
       FROM friend_requests fr
       JOIN users u ON u.id = fr.to_id
       WHERE fr.from_id = $1 AND fr.status = 'pending'
       ORDER BY fr.created_at DESC`,
      [userId]
    );
    return {
      incoming: incomingRows.map((r) => ({
        id: r.req_id,
        from: this.sanitizeUser(rowToUser(r)),
        createdAt: Number(r.req_created_at),
      })),
      outgoing: outgoingRows.map((r) => ({
        id: r.req_id,
        to: this.sanitizeUser(rowToUser(r)),
        createdAt: Number(r.req_created_at),
      })),
    };
  }

  async addDirectMessage(fromId, toId, text) {
    const clean = String(text || '').trim().slice(0, 400);
    if (!clean) return null;
    const id = `${Date.now()}_${crypto.randomInt(10000)}`;
    const timestamp = Date.now();
    await this.pool.query(
      'INSERT INTO direct_messages (id, from_id, to_id, text, timestamp) VALUES ($1, $2, $3, $4, $5)',
      [id, fromId, toId, clean, timestamp]
    );
    return { id, fromId, toId, text: clean, timestamp };
  }

  async getDirectMessages(userA, userB) {
    const { rows } = await this.pool.query(
      `SELECT * FROM (
         SELECT * FROM direct_messages
         WHERE (from_id = $1 AND to_id = $2) OR (from_id = $2 AND to_id = $1)
         ORDER BY timestamp DESC
         LIMIT 60
       ) sub
       ORDER BY timestamp ASC`,
      [userA, userB]
    );
    return rows.map((r) => ({
      id: r.id,
      fromId: r.from_id,
      toId: r.to_id,
      text: r.text,
      timestamp: Number(r.timestamp),
    }));
  }
}

module.exports = PgStore;
module.exports.resolveSsl = resolveSsl;
