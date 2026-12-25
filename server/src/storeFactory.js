const DataStore = require('./store');
const PgStore = require('./pgStore');

function createStore({ databaseUrl = process.env.DATABASE_URL } = {}) {
  if (databaseUrl && String(databaseUrl).trim()) {
    return new PgStore(String(databaseUrl).trim());
  }
  const store = new DataStore();
  store.storageType = 'json';
  store.init = async () => {};
  store.close = async () => {};
  return store;
}

module.exports = { createStore };
