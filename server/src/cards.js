const SUITS = ['S', 'H', 'D', 'C'];
const RANKS = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13];

function createDeck({ deckIndex = 0, includeJokers = 0 } = {}) {
  const deck = [];
  for (const suit of SUITS) {
    for (const rank of RANKS) {
      deck.push({
        id: `${suit}_${rank}_${deckIndex}`,
        suit,
        rank,
        deck: deckIndex,
        isJoker: false,
      });
    }
  }
  for (let i = 0; i < includeJokers; i += 1) {
    deck.push({
      id: `PJ_${i}_${deckIndex}`,
      suit: 'J',
      rank: 0,
      deck: deckIndex,
      isJoker: true,
    });
  }
  return deck;
}

function createDecks(count = 1, jokersPerDeck = 0) {
  const all = [];
  for (let i = 0; i < count; i += 1) {
    all.push(...createDeck({ deckIndex: i, includeJokers: jokersPerDeck }));
  }
  return all;
}

function shuffle(cards, rng = Math.random) {
  const arr = [...cards];
  for (let i = arr.length - 1; i > 0; i -= 1) {
    const j = Math.floor(rng() * (i + 1));
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}

function indianRummyPoint(card, wildRank) {
  if (!card) return 0;
  if (card.isJoker || (wildRank && card.rank === wildRank)) return 0;
  if (card.rank === 1 || card.rank >= 10) return 10;
  return card.rank;
}

function ginRummyPoint(card) {
  if (!card) return 0;
  if (card.rank >= 10) return 10;
  return card.rank;
}

function hazariPoint(card) {
  if (!card) return 0;
  if (card.rank === 1 || card.rank >= 10) return 10;
  return 5;
}

function hazariRankValue(rank) {
  return rank === 1 ? 14 : rank;
}

function isWildOrPrintedJoker(card, wildRank) {
  if (!card) return false;
  return Boolean(card.isJoker || (wildRank && card.rank === wildRank));
}

function sortCards(cards) {
  const suitOrder = { S: 0, H: 1, D: 2, C: 3, J: 4 };
  return [...cards].sort((a, b) => {
    if (suitOrder[a.suit] !== suitOrder[b.suit]) {
      return suitOrder[a.suit] - suitOrder[b.suit];
    }
    return a.rank - b.rank;
  });
}

function removeCardById(hand, cardId) {
  const idx = hand.findIndex((c) => c.id === cardId);
  if (idx === -1) return null;
  return hand.splice(idx, 1)[0];
}

module.exports = {
  SUITS,
  RANKS,
  createDeck,
  createDecks,
  shuffle,
  indianRummyPoint,
  ginRummyPoint,
  hazariPoint,
  hazariRankValue,
  isWildOrPrintedJoker,
  sortCards,
  removeCardById,
};
