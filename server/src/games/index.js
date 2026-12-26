const indianRummy = require('./indianRummy');
const ginRummy = require('./ginRummy');
const hazari = require('./hazari');
const twentyNine = require('./twentyNine');

const GAME_ENGINES = {
  indian_rummy: indianRummy,
  gin_rummy: ginRummy,
  hazari: hazari,
  twenty_nine: twentyNine,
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
