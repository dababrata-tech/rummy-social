function buildIceServers() {
  const servers = [
    { urls: 'stun:stun.l.google.com:19302' },
    { urls: 'stun:stun1.l.google.com:19302' },
  ];
  if (process.env.TURN_URL) {
    servers.push({
      urls: process.env.TURN_URL,
      username: process.env.TURN_USERNAME || '',
      credential: process.env.TURN_CREDENTIAL || '',
    });
  }
  return servers;
}

module.exports = {
  PORT: Number(process.env.PORT) || 3000,
  CORS_ORIGIN: process.env.CORS_ORIGIN || '*',
  ICE_SERVERS: buildIceServers(),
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
