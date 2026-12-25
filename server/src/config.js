function buildIceServers(env = process.env) {
  if (env.ICE_SERVERS_JSON) {
    try {
      const parsed = JSON.parse(env.ICE_SERVERS_JSON);
      if (Array.isArray(parsed) && parsed.length > 0) return parsed;
    } catch (err) {
      console.warn('Invalid ICE_SERVERS_JSON, falling back to default STUN/TURN:', err.message);
    }
  }

  const servers = [
    { urls: 'stun:stun.l.google.com:19302' },
    { urls: 'stun:stun1.l.google.com:19302' },
  ];

  const turnRaw = env.TURN_URLS || env.TURN_URL || '';
  const turnUrls = turnRaw
    .split(',')
    .map((u) => u.trim())
    .filter(Boolean);

  if (turnUrls.length > 0) {
    servers.push({
      urls: turnUrls.length === 1 ? turnUrls[0] : turnUrls,
      username: env.TURN_USERNAME || '',
      credential: env.TURN_CREDENTIAL || '',
    });
  }
  return servers;
}

function hasTurnServer(iceServers) {
  return (iceServers || []).some((entry) => {
    const urls = Array.isArray(entry.urls) ? entry.urls : [entry.urls];
    return urls.some((u) => typeof u === 'string' && /^turns?:/i.test(u));
  });
}

const ICE_SERVERS = buildIceServers();

module.exports = {
  PORT: Number(process.env.PORT) || 3000,
  CORS_ORIGIN: process.env.CORS_ORIGIN || '*',
  ICE_SERVERS,
  TURN_ENABLED: hasTurnServer(ICE_SERVERS),
  buildIceServers,
  hasTurnServer,
  MAX_CHAT_HISTORY: 80,
  ROOM_CODE_LENGTH: 6,
  GAMES: {
    indian_rummy: {
      id: 'indian_rummy',
      minPlayers: 2,
      maxPlayers: 4,
      nameEn: 'Indian Rummy (13 Cards)',
      nameBn: 'ইন্ডিয়ান রামি (১৩ কার্ড)',
    },
    gin_rummy: {
      id: 'gin_rummy',
      minPlayers: 2,
      maxPlayers: 2,
      nameEn: 'Gin Rummy',
      nameBn: 'জিন রামি',
    },
    hazari: {
      id: 'hazari',
      minPlayers: 4,
      maxPlayers: 4,
      nameEn: 'Hazari',
      nameBn: 'হাজারী',
    },
  },
};
