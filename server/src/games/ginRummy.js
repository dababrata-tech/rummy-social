const {
  createDecks,
  shuffle,
  ginRummyPoint,
  sortCards,
  removeCardById,
} = require('../cards');

const TARGET_SCORE = 100;

function findAllMelds(cards) {
  const melds = [];

  // Sets (same rank, 3 or 4 cards)
  const byRank = new Map();
  cards.forEach((c, idx) => {
    if (!byRank.has(c.rank)) byRank.set(c.rank, []);
    byRank.get(c.rank).push(idx);
  });
  for (const indices of byRank.values()) {
    if (indices.length >= 3) {
      melds.push({ type: 'set', indices: [...indices] });
      if (indices.length === 4) {
        for (let skip = 0; skip < 4; skip += 1) {
          melds.push({
            type: 'set',
            indices: indices.filter((_, i) => i !== skip),
          });
        }
      }
    }
  }

  // Runs (same suit, consecutive ranks, size >= 3, Ace low)
  const bySuit = new Map();
  cards.forEach((c, idx) => {
    if (!bySuit.has(c.suit)) bySuit.set(c.suit, []);
    bySuit.get(c.suit).push({ idx, rank: c.rank });
  });
  for (const suitCards of bySuit.values()) {
    suitCards.sort((a, b) => a.rank - b.rank);
    let start = 0;
    while (start < suitCards.length) {
      let end = start;
      while (
        end + 1 < suitCards.length &&
        suitCards[end + 1].rank === suitCards[end].rank + 1
      ) {
        end += 1;
      }
      const len = end - start + 1;
      if (len >= 3) {
        for (let i = start; i <= end - 2; i += 1) {
          for (let j = i + 2; j <= end; j += 1) {
            melds.push({
              type: 'run',
              indices: suitCards.slice(i, j + 1).map((x) => x.idx),
            });
          }
        }
      }
      start = end + 1;
    }
  }

  return melds;
}

function calculateOptimalMelds(cards) {
  const melds = findAllMelds(cards);
  const fullMask = (1 << cards.length) - 1;
  let bestDeadwood = cards.reduce((s, c) => s + ginRummyPoint(c), 0);
  let bestUsedMask = 0;
  let bestMelds = [];

  const meldMasks = melds.map((m) => ({
    ...m,
    mask: m.indices.reduce((mask, i) => mask | (1 << i), 0),
  }));

  function deadwoodForMask(usedMask) {
    let sum = 0;
    for (let i = 0; i < cards.length; i += 1) {
      if ((usedMask & (1 << i)) === 0) {
        sum += ginRummyPoint(cards[i]);
      }
    }
    return sum;
  }

  function dfs(startIdx, usedMask, picked) {
    const dw = deadwoodForMask(usedMask);
    if (dw < bestDeadwood) {
      bestDeadwood = dw;
      bestUsedMask = usedMask;
      bestMelds = [...picked];
    }
    if (bestDeadwood === 0 || usedMask === fullMask) return;

    for (let i = startIdx; i < meldMasks.length; i += 1) {
      const m = meldMasks[i];
      if ((usedMask & m.mask) !== 0) continue;
      picked.push(m);
      dfs(i + 1, usedMask | m.mask, picked);
      picked.pop();
      if (bestDeadwood === 0) return;
    }
  }

  dfs(0, 0, []);

  const unmelded = [];
  for (let i = 0; i < cards.length; i += 1) {
    if ((bestUsedMask & (1 << i)) === 0) {
      unmelded.push(cards[i]);
    }
  }

  return {
    deadwood: bestDeadwood,
    melds: bestMelds.map((m) => ({
      type: m.type,
      cards: m.indices.map((i) => cards[i]),
    })),
    unmelded,
  };
}

function applyLayoffs(knockerMelds, opponentUnmelded) {
  const remaining = [...opponentUnmelded];
  const melds = knockerMelds.map((m) => ({ type: m.type, cards: [...m.cards] }));

  let changed = true;
  while (changed) {
    changed = false;
    for (let i = remaining.length - 1; i >= 0; i -= 1) {
      const card = remaining[i];
      for (const meld of melds) {
        if (meld.type === 'set' && meld.cards.length < 4 && card.rank === meld.cards[0].rank) {
          meld.cards.push(card);
          remaining.splice(i, 1);
          changed = true;
          break;
        }
        if (meld.type === 'run' && card.suit === meld.cards[0].suit) {
          const ranks = meld.cards.map((c) => c.rank).sort((a, b) => a - b);
          if (card.rank === ranks[0] - 1 || card.rank === ranks[ranks.length - 1] + 1) {
            meld.cards.push(card);
            remaining.splice(i, 1);
            changed = true;
            break;
          }
        }
      }
    }
  }

  return remaining;
}

function createInitialState(players, existingTotals = {}) {
  const deck = shuffle(createDecks(1, 0));
  const hands = {};
  const roundScores = {};
  const totalScores = {};

  for (const p of players) {
    hands[p.id] = sortCards(deck.splice(0, 10));
    roundScores[p.id] = 0;
    totalScores[p.id] = existingTotals[p.id] || 0;
  }

  const firstOpen = deck.pop();

  return {
    gameId: 'gin_rummy',
    players: players.map((p) => ({ id: p.id, name: p.name })),
    hands,
    closedDeck: deck,
    openDeck: [firstOpen],
    currentTurnIndex: 0,
    firstPassCount: 0,
    phase: 'first_pass', // first_pass | draw | discard | round_over | match_over
    roundScores,
    totalScores,
    winnerId: null,
    matchWinnerId: null,
    lastAction: null,
    showdown: null,
  };
}

function resolveShowdown(state, knockerId, isGin) {
  const opponent = state.players.find((p) => p.id !== knockerId);
  const knockerResult = calculateOptimalMelds(state.hands[knockerId]);
  const opponentResult = calculateOptimalMelds(state.hands[opponent.id]);

  let knockerDw = knockerResult.deadwood;
  let oppUnmelded = opponentResult.unmelded;
  if (!isGin) {
    oppUnmelded = applyLayoffs(knockerResult.melds, opponentResult.unmelded);
  }
  const oppDw = oppUnmelded.reduce((s, c) => s + ginRummyPoint(c), 0);

  let outcome;
  let winnerId;
  let points;

  if (isGin) {
    outcome = 'gin';
    winnerId = knockerId;
    points = 25 + oppDw;
  } else if (knockerDw < oppDw) {
    outcome = 'knock';
    winnerId = knockerId;
    points = oppDw - knockerDw;
  } else {
    outcome = 'undercut';
    winnerId = opponent.id;
    points = knockerDw - oppDw + 25;
  }

  state.roundScores[winnerId] = points;
  state.totalScores[winnerId] += points;
  state.winnerId = winnerId;

  if (state.totalScores[winnerId] >= TARGET_SCORE) {
    state.phase = 'match_over';
    state.matchWinnerId = winnerId;
  } else {
    state.phase = 'round_over';
  }

  state.showdown = {
    knockerId,
    outcome,
    winnerId,
    points,
    knockerDeadwood: knockerDw,
    opponentDeadwood: oppDw,
    revealedHands: { ...state.hands },
    melds: {
      [knockerId]: knockerResult.melds,
      [opponent.id]: opponentResult.melds,
    },
  };
}

function handleAction(state, playerId, action) {
  if (state.phase === 'round_over' || state.phase === 'match_over') {
    if (action.type === 'next_round') {
      const totals = state.phase === 'match_over' ? {} : state.totalScores;
      return { ok: true, state: createInitialState(state.players, totals) };
    }
    return { ok: false, error: 'Round is over' };
  }

  const currentPlayer = state.players[state.currentTurnIndex];
  if (!currentPlayer || currentPlayer.id !== playerId) {
    return { ok: false, error: 'Not your turn' };
  }

  const hand = state.hands[playerId];

  if (state.phase === 'first_pass') {
    if (action.type === 'pass') {
      state.firstPassCount += 1;
      state.lastAction = { playerId, type: 'pass' };
      if (state.firstPassCount >= 2) {
        state.phase = 'draw';
        state.currentTurnIndex = 0;
      } else {
        state.currentTurnIndex = (state.currentTurnIndex + 1) % 2;
      }
      return { ok: true, state };
    }
    if (action.type === 'draw_open') {
      const card = state.openDeck.pop();
      hand.push(card);
      state.phase = 'discard';
      state.lastAction = { playerId, type: 'draw_open', card };
      return { ok: true, state };
    }
    return { ok: false, error: 'Take open card or pass' };
  }

  if (action.type === 'draw_closed') {
    if (state.phase !== 'draw') return { ok: false, error: 'Discard a card first' };
    if (state.closedDeck.length <= 2) {
      // Standard draw when only 2 cards remain
      state.phase = 'round_over';
      state.winnerId = null;
      state.showdown = {
        outcome: 'draw',
        winnerId: null,
        points: 0,
        revealedHands: { ...state.hands },
      };
      return { ok: true, state };
    }
    hand.push(state.closedDeck.pop());
    state.phase = 'discard';
    state.lastAction = { playerId, type: 'draw_closed' };
    return { ok: true, state };
  }

  if (action.type === 'draw_open') {
    if (state.phase !== 'draw') return { ok: false, error: 'Discard a card first' };
    if (state.openDeck.length === 0) return { ok: false, error: 'Open pile empty' };
    const card = state.openDeck.pop();
    hand.push(card);
    state.phase = 'discard';
    state.lastAction = { playerId, type: 'draw_open', card };
    return { ok: true, state };
  }

  if (action.type === 'discard') {
    if (state.phase !== 'discard') return { ok: false, error: 'Draw a card first' };
    const removed = removeCardById(hand, action.cardId);
    if (!removed) return { ok: false, error: 'Card not found in hand' };
    state.openDeck.push(removed);
    state.phase = 'draw';
    state.currentTurnIndex = (state.currentTurnIndex + 1) % 2;
    state.lastAction = { playerId, type: 'discard', card: removed };
    return { ok: true, state };
  }

  if (action.type === 'knock' || action.type === 'gin') {
    if (state.phase !== 'discard') return { ok: false, error: 'Draw a card first' };
    const removed = removeCardById(hand, action.cardId);
    if (!removed) return { ok: false, error: 'Discard card not found in hand' };

    const check = calculateOptimalMelds(hand);
    if (action.type === 'gin' && check.deadwood !== 0) {
      hand.push(removed);
      return { ok: false, error: `Cannot Gin with deadwood ${check.deadwood}` };
    }
    if (action.type === 'knock' && check.deadwood > 10) {
      hand.push(removed);
      return { ok: false, error: `Deadwood must be <= 10 to knock (currently ${check.deadwood})` };
    }

    state.openDeck.push(removed);
    const isGin = check.deadwood === 0;
    state.lastAction = { playerId, type: isGin ? 'gin' : 'knock', card: removed };
    resolveShowdown(state, playerId, isGin);
    return { ok: true, state };
  }

  return { ok: false, error: `Unknown action: ${action.type}` };
}

function getClientView(state, playerId) {
  const currentPlayer = state.players[state.currentTurnIndex];
  const myHand = state.hands[playerId] || [];
  const optimal = myHand.length === 10 ? calculateOptimalMelds(myHand) : null;

  return {
    gameId: state.gameId,
    phase: state.phase,
    targetScore: TARGET_SCORE,
    currentTurnPlayerId: currentPlayer ? currentPlayer.id : null,
    myHand,
    myDeadwood: optimal ? optimal.deadwood : null,
    closedDeckCount: state.closedDeck.length,
    openTopCard: state.openDeck.length > 0 ? state.openDeck[state.openDeck.length - 1] : null,
    openDeckCount: state.openDeck.length,
    players: state.players.map((p) => ({
      id: p.id,
      name: p.name,
      cardCount: (state.hands[p.id] || []).length,
      roundScore: state.roundScores[p.id] || 0,
      totalScore: state.totalScores[p.id] || 0,
    })),
    winnerId: state.winnerId,
    matchWinnerId: state.matchWinnerId,
    revealedHands:
      state.phase === 'round_over' || state.phase === 'match_over'
        ? state.hands
        : null,
    lastAction: state.lastAction,
    showdown: state.showdown,
  };
}

module.exports = {
  id: 'gin_rummy',
  minPlayers: 2,
  maxPlayers: 2,
  createInitialState,
  handleAction,
  getClientView,
  calculateOptimalMelds,
  applyLayoffs,
};
