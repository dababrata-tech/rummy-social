const indianRummy = require('./indianRummy');
const ginRummy = require('./ginRummy');
const hazari = require('./hazari');

// Registry makes it easy to plug in a 4th custom game later
const GAME_ENGINES = {
  indian_rummy: indianRummy,
  gin_rummy: ginRummy,
  hazari: hazari,
};

function getGameEngine(gameId) {
  return GAME_ENGINES[gameId] || null;
}

function listGames() {
  return Object.keys(GAME_ENGINES);
}

module.exports = {
  GAME_ENGINES,
  getGameEngine,
  listGames,
};
