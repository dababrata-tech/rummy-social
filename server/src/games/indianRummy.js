const {
  createDecks,
  shuffle,
  indianRummyPoint,
  isWildOrPrintedJoker,
  sortCards,
  removeCardById,
} = require('../cards');

function checkSequenceRanks(ranks, jokerCount) {
  if (ranks.length === 0) return true;
  const unique = new Set(ranks);
  if (unique.size !== ranks.length) return false;
  const sorted = [...ranks].sort((a, b) => a - b);
  let gaps = 0;
  for (let i = 1; i < sorted.length; i += 1) {
    gaps += sorted[i] - sorted[i - 1] - 1;
  }
  return gaps <= jokerCount;
}

function isPureSequence(cards) {
  if (!Array.isArray(cards) || cards.length < 3) return false;
  if (cards.some((c) => c.isJoker)) return false;
  const suit = cards[0].suit;
  if (suit === 'J' || !cards.every((c) => c.suit === suit)) return false;

  const lowRanks = cards.map((c) => c.rank);
  if (checkSequenceRanks(lowRanks, 0)) return true;

  if (lowRanks.includes(1)) {
    const highRanks = lowRanks.map((r) => (r === 1 ? 14 : r));
    if (checkSequenceRanks(highRanks, 0)) return true;
  }
  return false;
}

function isImpureSequence(cards, wildRank) {
  if (!Array.isArray(cards) || cards.length < 3) return false;
  const regulars = cards.filter((c) => !isWildOrPrintedJoker(c, wildRank));
  const jokerCount = cards.length - regulars.length;
  if (regulars.length === 0) return false;

  const suit = regulars[0].suit;
  if (suit === 'J' || !regulars.every((c) => c.suit === suit)) return false;

  const lowRanks = regulars.map((c) => c.rank);
  if (checkSequenceRanks(lowRanks, jokerCount)) return true;

  if (lowRanks.includes(1)) {
    const highRanks = lowRanks.map((r) => (r === 1 ? 14 : r));
    if (checkSequenceRanks(highRanks, jokerCount)) return true;
  }
  return false;
}

function isValidSet(cards, wildRank) {
  if (!Array.isArray(cards) || cards.length < 3 || cards.length > 4) return false;
  const regulars = cards.filter((c) => !isWildOrPrintedJoker(c, wildRank));
  if (regulars.length === 0) return false;

  const rank = regulars[0].rank;
  const suits = new Set();
  for (const c of regulars) {
    if (c.rank !== rank || c.suit === 'J') return false;
    if (suits.has(c.suit)) return false;
    suits.add(c.suit);
  }
  return true;
}

function classifyGroup(cards, wildRank) {
  if (isPureSequence(cards)) return 'pure_sequence';
  if (isImpureSequence(cards, wildRank)) return 'impure_sequence';
  if (isValidSet(cards, wildRank)) return 'set';
  return 'invalid';
}

function validateDeclaration(groups, wildRank) {
  const counts = { pure: 0, impure: 0, sets: 0, invalid: 0 };
  let totalCards = 0;

  for (const g of groups) {
    totalCards += g.length;
    const type = classifyGroup(g, wildRank);
    if (type === 'pure_sequence') counts.pure += 1;
    else if (type === 'impure_sequence') counts.impure += 1;
    else if (type === 'set') counts.sets += 1;
    else counts.invalid += 1;
  }

  const totalSequences = counts.pure + counts.impure;
  const valid =
    totalCards === 13 &&
    counts.invalid === 0 &&
    counts.pure >= 1 &&
    totalSequences >= 2;

  return { valid, counts, totalCards };
}

function calculateLoserPenalty(groups, hand, wildRank) {
  const fallbackAll = () =>
    Math.min(
      80,
      hand.reduce((sum, c) => sum + indianRummyPoint(c, wildRank), 0)
    );

  if (!Array.isArray(groups) || groups.length === 0) {
    return fallbackAll();
  }

  let hasPure = false;
  let unmeldedPoints = 0;
  for (const g of groups) {
    const type = classifyGroup(g, wildRank);
    if (type === 'pure_sequence') {
      hasPure = true;
    } else if (type === 'invalid') {
      unmeldedPoints += g.reduce(
        (sum, c) => sum + indianRummyPoint(c, wildRank),
        0
      );
    }
  }
  if (!hasPure) return fallbackAll();
  return Math.min(80, unmeldedPoints);
}

function resolveGroupsFromIds(hand, groupIds) {
  if (!Array.isArray(groupIds)) return null;
  const map = new Map(hand.map((c) => [c.id, c]));
  const used = new Set();
  const resolved = [];

  for (const ids of groupIds) {
    if (!Array.isArray(ids) || ids.length === 0) continue;
    const group = [];
    for (const id of ids) {
      if (!map.has(id) || used.has(id)) return null;
      used.add(id);
      group.push(map.get(id));
    }
    resolved.push(group);
  }

  if (used.size !== hand.length) return null;
  return resolved;
}

function reshuffleIfNeeded(state) {
  if (state.closedDeck.length > 0) return;
  if (state.openDeck.length <= 1) return;
  const top = state.openDeck.pop();
  state.closedDeck = shuffle(state.openDeck);
  state.openDeck = [top];
}

function nextActivePlayerIndex(state, fromIndex) {
  const n = state.players.length;
  for (let step = 1; step <= n; step += 1) {
    const idx = (fromIndex + step) % n;
    if (!state.dropped[state.players[idx].id]) return idx;
  }
  return fromIndex;
}

function createInitialState(players, existingTotals = {}) {
  const deck = shuffle(createDecks(2, 1));
  const hands = {};
  const dropped = {};
  const turnCounts = {};
  const roundScores = {};
  const totalScores = {};

  for (const p of players) {
    hands[p.id] = sortCards(deck.splice(0, 13));
    dropped[p.id] = false;
    turnCounts[p.id] = 0;
    roundScores[p.id] = 0;
    totalScores[p.id] = existingTotals[p.id] || 0;
  }

  const wildCard = deck.pop();
  const wildRank = wildCard.isJoker ? 1 : wildCard.rank;
  const firstOpen = deck.pop();

  return {
    gameId: 'indian_rummy',
    players: players.map((p) => ({ id: p.id, name: p.name })),
    hands,
    closedDeck: deck,
    openDeck: [firstOpen],
    wildCard,
    wildRank,
    currentTurnIndex: 0,
    phase: 'draw', // draw | discard | round_over
    dropped,
    turnCounts,
    roundScores,
    totalScores,
    winnerId: null,
    lastAction: null,
    declarationInfo: null,
  };
}

function finishRound(state, winnerId, reason, declaredGroupsByPlayer = {}) {
  state.phase = 'round_over';
  state.winnerId = winnerId;

  for (const p of state.players) {
    if (p.id === winnerId) {
      state.roundScores[p.id] = 0;
    } else if (state.dropped[p.id]) {
      // Already assigned when dropped
    } else {
      const penalty = calculateLoserPenalty(
        declaredGroupsByPlayer[p.id],
        state.hands[p.id],
        state.wildRank
      );
      state.roundScores[p.id] = penalty;
    }
    state.totalScores[p.id] += state.roundScores[p.id];
  }

  state.declarationInfo = {
    winnerId,
    reason,
    revealedHands: { ...state.hands },
  };
}

function handleAction(state, playerId, action) {
  if (state.phase === 'round_over') {
    if (action.type === 'next_round') {
      return { ok: true, state: createInitialState(state.players, state.totalScores) };
    }
    return { ok: false, error: 'Round is already over' };
  }

  const currentPlayer = state.players[state.currentTurnIndex];
  if (!currentPlayer || currentPlayer.id !== playerId) {
    return { ok: false, error: 'Not your turn' };
  }
  if (state.dropped[playerId]) {
    return { ok: false, error: 'You have already dropped' };
  }

  const hand = state.hands[playerId];

  if (action.type === 'drop') {
    const isFirstDrop = state.turnCounts[playerId] === 0 && state.phase === 'draw';
    const penalty = isFirstDrop ? 20 : 40;
    state.dropped[playerId] = true;
    state.roundScores[playerId] = penalty;
    state.lastAction = { playerId, type: 'drop', penalty };

    const remaining = state.players.filter((p) => !state.dropped[p.id]);
    if (remaining.length === 1) {
      finishRound(state, remaining[0].id, 'last_standing');
    } else {
      state.currentTurnIndex = nextActivePlayerIndex(state, state.currentTurnIndex);
      state.phase = 'draw';
    }
    return { ok: true, state };
  }

  if (action.type === 'draw_closed') {
    if (state.phase !== 'draw') {
      return { ok: false, error: 'Must discard a card first' };
    }
    reshuffleIfNeeded(state);
    if (state.closedDeck.length === 0) {
      return { ok: false, error: 'No cards left in closed deck' };
    }
    const card = state.closedDeck.pop();
    hand.push(card);
    state.phase = 'discard';
    state.lastAction = { playerId, type: 'draw_closed' };
    return { ok: true, state };
  }

  if (action.type === 'draw_open') {
    if (state.phase !== 'draw') {
      return { ok: false, error: 'Must discard a card first' };
    }
    if (state.openDeck.length === 0) {
      return { ok: false, error: 'Open pile is empty' };
    }
    const card = state.openDeck.pop();
    hand.push(card);
    state.phase = 'discard';
    state.lastAction = { playerId, type: 'draw_open', card };
    return { ok: true, state };
  }

  if (action.type === 'discard') {
    if (state.phase !== 'discard') {
      return { ok: false, error: 'Draw a card first' };
    }
    const removed = removeCardById(hand, action.cardId);
    if (!removed) {
      return { ok: false, error: 'Card not found in hand' };
    }
    state.openDeck.push(removed);
    state.turnCounts[playerId] += 1;
    state.phase = 'draw';
    state.currentTurnIndex = nextActivePlayerIndex(state, state.currentTurnIndex);
    state.lastAction = { playerId, type: 'discard', card: removed };
    return { ok: true, state };
  }

  if (action.type === 'declare') {
    if (state.phase !== 'discard') {
      return { ok: false, error: 'Draw a card before declaring' };
    }
    const finishCard = removeCardById(hand, action.finishCardId);
    if (!finishCard) {
      return { ok: false, error: 'Finish card not found in hand' };
    }

    const resolvedGroups = resolveGroupsFromIds(hand, action.groups);
    if (!resolvedGroups) {
      // Restore card if payload malformed
      hand.push(finishCard);
      return { ok: false, error: 'Invalid groups payload' };
    }

    const result = validateDeclaration(resolvedGroups, state.wildRank);
    if (result.valid) {
      state.openDeck.push(finishCard);
      state.lastAction = { playerId, type: 'declare', valid: true };
      finishRound(state, playerId, 'valid_declare', { [playerId]: resolvedGroups });
      return { ok: true, state };
    }

    // Wrong show penalty: 80 points & player is dropped from this round
    state.openDeck.push(finishCard);
    state.dropped[playerId] = true;
    state.roundScores[playerId] = 80;
    state.lastAction = { playerId, type: 'declare', valid: false, penalty: 80 };

    const remaining = state.players.filter((p) => !state.dropped[p.id]);
    if (remaining.length === 1) {
      finishRound(state, remaining[0].id, 'wrong_declare_win');
    } else {
      state.currentTurnIndex = nextActivePlayerIndex(state, state.currentTurnIndex);
      state.phase = 'draw';
    }
    return { ok: true, state };
  }

  return { ok: false, error: `Unknown action: ${action.type}` };
}

function getClientView(state, playerId) {
  const currentPlayer = state.players[state.currentTurnIndex];
  return {
    gameId: state.gameId,
    phase: state.phase,
    currentTurnPlayerId: currentPlayer ? currentPlayer.id : null,
    myHand: state.hands[playerId] || [],
    wildCard: state.wildCard,
    wildRank: state.wildRank,
    closedDeckCount: state.closedDeck.length,
    openTopCard: state.openDeck.length > 0 ? state.openDeck[state.openDeck.length - 1] : null,
    openDeckCount: state.openDeck.length,
    players: state.players.map((p) => ({
      id: p.id,
      name: p.name,
      cardCount: (state.hands[p.id] || []).length,
      dropped: Boolean(state.dropped[p.id]),
      roundScore: state.roundScores[p.id] || 0,
      totalScore: state.totalScores[p.id] || 0,
    })),
    winnerId: state.winnerId,
    lastAction: state.lastAction,
    declarationInfo: state.declarationInfo,
  };
}

module.exports = {
  id: 'indian_rummy',
  minPlayers: 2,
  maxPlayers: 4,
  createInitialState,
  handleAction,
  getClientView,
  // Exported for testing & reuse
  isPureSequence,
  isImpureSequence,
  isValidSet,
  classifyGroup,
  validateDeclaration,
  calculateLoserPenalty,
};
