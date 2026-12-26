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

function getAppReleaseInfo(env = process.env) {
  return {
    versionCode: Number(env.APP_VERSION_CODE) || 6,
    versionName: env.APP_VERSION_NAME || '1.5.0',
    apkUrl:
      env.APP_APK_URL ||
      'https://github.com/dababrata-tech/rummy-social/releases/latest/download/rummy-release.apk',
    releaseNotesBn:
      env.APP_RELEASE_NOTES_BN ||
      'নতুন রামি নিয়ম: শুধু খোলা কার্ডের পয়েন্ট, ২৫০ পয়েন্টে ম্যাচ শেষ, G (কালার রান) ডিক্লেয়ারে ডাবল (×2) পয়েন্ট, খেলা শেষে সবার কার্ড দেখা এবং প্রফেশনাল নিয়ম গাইড!',
    releaseNotesEn:
      env.APP_RELEASE_NOTES_EN ||
      'New Rummy rules: ungrouped cards only, 250-pt match bust, G (all-runs) x2 double penalty, view all players’ cards after round, and pro Rules guide!',
    forceUpdate: env.APP_FORCE_UPDATE === 'true',
  };
}

const ICE_SERVERS = buildIceServers();

module.exports = {
  PORT: Number(process.env.PORT) || 3000,
  CORS_ORIGIN: process.env.CORS_ORIGIN || '*',
  ICE_SERVERS,
  TURN_ENABLED: hasTurnServer(ICE_SERVERS),
  RECONNECT_GRACE_MS: Number(process.env.RECONNECT_GRACE_MS) || 120 * 1000,
  buildIceServers,
  hasTurnServer,
  getAppReleaseInfo,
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
    twenty_nine: {
      id: 'twenty_nine',
      minPlayers: 4,
      maxPlayers: 4,
      nameEn: 'Twenty-Nine (29)',
      nameBn: 'টুয়েন্টি নাইন (২৯)',
    },
  },
};
