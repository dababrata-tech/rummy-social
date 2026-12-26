const { createDeck, shuffle, removeCardById } = require('../cards');

// Twenty-Nine (29) — Classic 4-player Bangladeshi partnership trick-taking game
// 32 cards: J, 9, A, 10, K, Q, 8, 7 of each suit
const VALID_RANKS = new Set([1, 7, 8, 9, 10, 11, 12, 13]);
const RANK_STRENGTH = {
  11: 8, // J (3 pts)
  9: 7,  // 9 (2 pts)
  1: 6,  // A (1 pt)
  10: 5, // 10 (1 pt)
  13: 4, // K (0)
  12: 3, // Q (0)
  8: 2,  // 8 (0)
  7: 1,  // 7 (0)
};
const CARD_POINTS = {
  11: 3,
  9: 2,
  1: 1,
  10: 1,
  13: 0,
  12: 0,
  8: 0,
  7: 0,
};

function cardPoints(card) {
  return card ? (CARD_POINTS[card.rank] || 0) : 0;
}

function cardStrength(card) {
  return card ? (RANK_STRENGTH[card.rank] || 0) : 0;
}

function createTwentyNineDeck() {
  return createDeck({ deckIndex: 0, includeJokers: 0 }).filter((c) => VALID_RANKS.has(c.rank));
}

function sortTwentyNineHand(cards) {
  const suitOrder = { S: 0, H: 1, D: 2, C: 3 };
  return [...cards].sort((a, b) => {
    if (suitOrder[a.suit] !== suitOrder[b.suit]) return suitOrder[a.suit] - suitOrder[b.suit];
    return cardStrength(b) - cardStrength(a);
  });
}

function teamOfSeat(index) {
  return index % 2 === 0 ? 0 : 1; // 0 & 2 = Team A (0), 1 & 3 = Team B (1)
}

function trickWinner(trick, trumpSuit, trumpRevealed) {
  if (!trick || trick.length === 0) return null;
  const leadSuit = trick[0].card.suit;
  let best = trick[0];
  for (let i = 1; i < trick.length; i += 1) {
    const entry = trick[i];
    const bestIsTrump = trumpRevealed && best.card.suit === trumpSuit;
    const entryIsTrump = trumpRevealed && entry.card.suit === trumpSuit;

    if (entryIsTrump && !bestIsTrump) {
      best = entry;
    } else if (entryIsTrump && bestIsTrump) {
      if (cardStrength(entry.card) > cardStrength(best.card)) best = entry;
    } else if (!bestIsTrump && entry.card.suit === leadSuit && best.card.suit === leadSuit) {
      if (cardStrength(entry.card) > cardStrength(best.card)) best = entry;
    }
  }
  return best;
}

function createInitialState(players, existingTotals = {}) {
  const deck = shuffle(createTwentyNineDeck());
  const hands = {};
  const reserve = {};
  const roundScores = {};
  const totalScores = {};

  for (const p of players) {
    hands[p.id] = sortTwentyNineHand(deck.splice(0, 4));
    reserve[p.id] = deck.splice(0, 4);
    roundScores[p.id] = 0;
    totalScores[p.id] = existingTotals[p.id] || 0;
  }

  return {
    gameId: 'twenty_nine',
    players: players.map((p, idx) => ({ id: p.id, name: p.name, team: teamOfSeat(idx) })),
    hands,
    reserve,
    phase: 'bidding', // bidding | trump_select | playing | round_over
    currentTurnIndex: 0,
    bidderId: null,
    highestBid: 0,
    bidsPassed: {},
    trumpSuit: null,
    trumpRevealed: false,
    trick: [], // [{ playerId, card }]
    tricksPlayed: 0,
    teamPoints: [0, 0],
    lastTrickWinnerId: null,
    roundScores,
    totalScores,
    winnerId: null,
    winningTeam: null,
    lastAction: null,
  };
}

function seatIndexOf(state, playerId) {
  return state.players.findIndex((p) => p.id === playerId);
}

function dealRemainingCards(state) {
  for (const p of state.players) {
    const extra = state.reserve[p.id] || [];
    state.hands[p.id] = sortTwentyNineHand([...(state.hands[p.id] || []), ...extra]);
    state.reserve[p.id] = [];
  }
}

function nextActiveBidderIndex(state, fromIndex) {
  for (let step = 1; step <= 4; step += 1) {
    const idx = (fromIndex + step) % 4;
    if (!state.bidsPassed[state.players[idx].id]) return idx;
  }
  return fromIndex;
}

function handleAction(state, playerId, action) {
  if (state.phase === 'round_over') {
    if (action.type === 'next_round') {
      return { ok: true, state: createInitialState(state.players, state.totalScores) };
    }
    return { ok: false, error: 'Round is over' };
  }

  const currentPlayer = state.players[state.currentTurnIndex];
  if (!currentPlayer || currentPlayer.id !== playerId) {
    return { ok: false, error: 'Not your turn' };
  }

  if (state.phase === 'bidding') {
    if (action.type === 'pass') {
      state.bidsPassed[playerId] = true;
      state.lastAction = { playerId, type: 'pass' };
      const remaining = state.players.filter((p) => !state.bidsPassed[p.id]);
      if (state.highestBid === 0 && remaining.length === 0) {
        // Everyone passed -> redeal with forced bidder seat 0 at 16
        state.bidderId = state.players[0].id;
        state.highestBid = 16;
        state.phase = 'trump_select';
        state.currentTurnIndex = 0;
        return { ok: true, state };
      }
      if (state.highestBid > 0 && remaining.length <= 1) {
        state.phase = 'trump_select';
        state.currentTurnIndex = seatIndexOf(state, state.bidderId);
        return { ok: true, state };
      }
      state.currentTurnIndex = nextActiveBidderIndex(state, state.currentTurnIndex);
      return { ok: true, state };
    }

    if (action.type === 'bid') {
      const value = Number(action.value);
      const minBid = state.highestBid === 0 ? 16 : state.highestBid + 1;
      if (!Number.isInteger(value) || value < minBid || value > 28) {
        return { ok: false, error: `Bid must be between ${minBid} and 28` };
      }
      state.highestBid = value;
      state.bidderId = playerId;
      state.lastAction = { playerId, type: 'bid', value };
      const remaining = state.players.filter((p) => !state.bidsPassed[p.id]);
      if (value === 28 || remaining.length <= 1) {
        state.phase = 'trump_select';
        state.currentTurnIndex = seatIndexOf(state, state.bidderId);
      } else {
        state.currentTurnIndex = nextActiveBidderIndex(state, state.currentTurnIndex);
      }
      return { ok: true, state };
    }

    return { ok: false, error: 'Place a bid (16-28) or pass' };
  }

  if (state.phase === 'trump_select') {
    if (action.type === 'select_trump') {
      const suit = String(action.suit || '').toUpperCase();
      if (!['S', 'H', 'D', 'C'].includes(suit)) {
        return { ok: false, error: 'Choose trump suit: S, H, D, or C' };
      }
      state.trumpSuit = suit;
      state.trumpRevealed = false;
      dealRemainingCards(state);
      state.phase = 'playing';
      state.currentTurnIndex = 0; // lead player starts trick 1
      state.lastAction = { playerId, type: 'select_trump' };
      return { ok: true, state };
    }
    return { ok: false, error: 'Select a trump suit first' };
  }

  if (state.phase === 'playing') {
    const hand = state.hands[playerId] || [];

    if (action.type === 'reveal_trump') {
      if (state.trick.length === 0) {
        return { ok: false, error: 'Cannot reveal trump on lead' };
      }
      const leadSuit = state.trick[0].card.suit;
      if (hand.some((c) => c.suit === leadSuit)) {
        return { ok: false, error: 'You still have the lead suit' };
      }
      state.trumpRevealed = true;
      state.lastAction = { playerId, type: 'reveal_trump', suit: state.trumpSuit };
      return { ok: true, state };
    }

    if (action.type === 'play_card') {
      const card = hand.find((c) => c.id === action.cardId);
      if (!card) return { ok: false, error: 'Card not found in hand' };

      if (state.trick.length > 0) {
        const leadSuit = state.trick[0].card.suit;
        const hasLead = hand.some((c) => c.suit === leadSuit);
        if (hasLead && card.suit !== leadSuit) {
          return { ok: false, error: 'Must follow the lead suit' };
        }
      }

      removeCardById(hand, action.cardId);
      state.trick.push({ playerId, card });
      state.lastAction = { playerId, type: 'play_card', card };

      if (state.trick.length < 4) {
        state.currentTurnIndex = (state.currentTurnIndex + 1) % 4;
        return { ok: true, state };
      }

      // Resolve completed trick
      const winnerEntry = trickWinner(state.trick, state.trumpSuit, state.trumpRevealed);
      const winSeat = seatIndexOf(state, winnerEntry.playerId);
      const winTeam = teamOfSeat(winSeat);
      let pts = state.trick.reduce((sum, e) => sum + cardPoints(e.card), 0);
      state.tricksPlayed += 1;
      if (state.tricksPlayed === 8) pts += 1; // Last trick bonus (+1 makes total 29!)

      state.teamPoints[winTeam] += pts;
      state.lastTrickWinnerId = winnerEntry.playerId;
      state.trick = [];

      if (state.tricksPlayed >= 8) {
        const bidTeam = teamOfSeat(seatIndexOf(state, state.bidderId));
        const bidSuccess = state.teamPoints[bidTeam] >= state.highestBid;
        const winTeamFinal = bidSuccess ? bidTeam : (1 - bidTeam);
        state.winningTeam = winTeamFinal;
        state.winnerId = state.players.find((p) => p.team === winTeamFinal).id;
        state.phase = 'round_over';

        for (const p of state.players) {
          const teamPts = state.teamPoints[p.team];
          state.roundScores[p.id] = p.team === winTeamFinal ? teamPts : 0;
          state.totalScores[p.id] += p.team === winTeamFinal ? 1 : 0;
        }
      } else {
        state.currentTurnIndex = winSeat;
      }

      return { ok: true, state };
    }
  }

  return { ok: false, error: `Unknown action: ${action.type}` };
}

function getClientView(state, playerId) {
  const currentPlayer = state.players[state.currentTurnIndex];
  const isBidder = state.bidderId === playerId;
  return {
    gameId: state.gameId,
    phase: state.phase,
    currentTurnPlayerId: currentPlayer ? currentPlayer.id : null,
    myHand: state.hands[playerId] || [],
    highestBid: state.highestBid,
    bidderId: state.bidderId,
    trumpSuit: state.trumpRevealed || isBidder ? state.trumpSuit : null,
    trumpRevealed: state.trumpRevealed,
    trick: state.trick,
    tricksPlayed: state.tricksPlayed,
    teamPoints: state.teamPoints,
    lastTrickWinnerId: state.lastTrickWinnerId,
    winningTeam: state.winningTeam,
    players: state.players.map((p) => ({
      id: p.id,
      name: p.name,
      team: p.team,
      cardCount: (state.hands[p.id] || []).length,
      roundScore: state.roundScores[p.id] || 0,
      totalScore: state.totalScores[p.id] || 0,
    })),
    winnerId: state.winnerId,
    lastAction: state.lastAction,
  };
}

module.exports = {
  id: 'twenty_nine',
  minPlayers: 4,
  maxPlayers: 4,
  createInitialState,
  handleAction,
  getClientView,
  cardPoints,
  cardStrength,
  trickWinner,
};
