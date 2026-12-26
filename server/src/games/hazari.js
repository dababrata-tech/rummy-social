const {
  createDecks,
  shuffle,
  hazariPoint,
  hazariRankValue,
  sortCards,
} = require('../cards');

const TARGET_SCORE = 1000;

// Category order: Troy(6) > Color Run(5) > Run(4) > Color(3) > Pair(2) > Indi(1)
const CATEGORY = {
  INDI: 1,
  PAIR: 2,
  COLOR: 3,
  RUN: 4,
  COLOR_RUN: 5,
  TROY: 6,
};

function evaluateThreeCardGroup(cards) {
  const vals = cards.map((c) => hazariRankValue(c.rank)).sort((a, b) => b - a);
  const suits = cards.map((c) => c.suit);
  const allSameSuit = suits[0] === suits[1] && suits[1] === suits[2];

  // Troy (three of a kind)
  if (vals[0] === vals[1] && vals[1] === vals[2]) {
    return { category: CATEGORY.TROY, name: 'troy', tiebreak: [vals[0]] };
  }

  // Run detection (A-K-Q highest, A-2-3 second highest, down to 4-3-2)
  let isRun = false;
  let runHigh = vals[0];
  if (vals[0] - 1 === vals[1] && vals[1] - 1 === vals[2]) {
    isRun = true;
    runHigh = vals[0];
  } else if (vals[0] === 14 && vals[1] === 3 && vals[2] === 2) {
    isRun = true;
    runHigh = 13.5; // A-2-3 ranks right below A-K-Q in standard Hazari
  }

  if (isRun && allSameSuit) {
    return { category: CATEGORY.COLOR_RUN, name: 'color_run', tiebreak: [runHigh] };
  }
  if (isRun) {
    return { category: CATEGORY.RUN, name: 'run', tiebreak: [runHigh] };
  }
  if (allSameSuit) {
    return { category: CATEGORY.COLOR, name: 'color', tiebreak: vals };
  }

  // Pair
  if (vals[0] === vals[1]) {
    return { category: CATEGORY.PAIR, name: 'pair', tiebreak: [vals[0], vals[2]] };
  }
  if (vals[1] === vals[2]) {
    return { category: CATEGORY.PAIR, name: 'pair', tiebreak: [vals[1], vals[0]] };
  }

  return { category: CATEGORY.INDI, name: 'indi', tiebreak: vals };
}

function compareEvaluations(a, b) {
  if (a.category !== b.category) return a.category - b.category;
  const len = Math.max(a.tiebreak.length, b.tiebreak.length);
  for (let i = 0; i < len; i += 1) {
    const diff = (a.tiebreak[i] || 0) - (b.tiebreak[i] || 0);
    if (diff !== 0) return diff;
  }
  return 0;
}

function evaluateGroup(cards) {
  if (cards.length === 3) return evaluateThreeCardGroup(cards);
  if (cards.length === 4) {
    // Best 3-card combo within the 4th group determines its strength
    let best = null;
    for (let skip = 0; skip < 4; skip += 1) {
      const sub = cards.filter((_, idx) => idx !== skip);
      const ev = evaluateThreeCardGroup(sub);
      if (!best || compareEvaluations(ev, best) > 0) best = ev;
    }
    return best;
  }
  throw new Error(`Invalid Hazari group length: ${cards.length}`);
}

function autoArrangeHand(hand) {
  const pool = [...hand];
  const groups = [];

  for (let g = 0; g < 3; g += 1) {
    let bestCombo = null;
    let bestEval = null;
    for (let i = 0; i < pool.length - 2; i += 1) {
      for (let j = i + 1; j < pool.length - 1; j += 1) {
        for (let k = j + 1; k < pool.length; k += 1) {
          const combo = [pool[i], pool[j], pool[k]];
          const ev = evaluateThreeCardGroup(combo);
          if (!bestEval || compareEvaluations(ev, bestEval) > 0) {
            bestEval = ev;
            bestCombo = [i, j, k];
          }
        }
      }
    }
    const chosen = bestCombo.map((idx) => pool[idx]);
    groups.push(chosen);
    // Remove from highest index down
    for (let m = bestCombo.length - 1; m >= 0; m -= 1) {
      pool.splice(bestCombo[m], 1);
    }
  }
  groups.push(pool); // remaining 4 cards
  return groups;
}

function resolveHazariGroups(hand, groupIds) {
  if (!Array.isArray(groupIds) || groupIds.length !== 4) return null;
  const expectedSizes = [3, 3, 3, 4];
  const map = new Map(hand.map((c) => [c.id, c]));
  const used = new Set();
  const resolved = [];

  for (let i = 0; i < 4; i += 1) {
    const ids = groupIds[i];
    if (!Array.isArray(ids) || ids.length !== expectedSizes[i]) return null;
    const grp = [];
    for (const id of ids) {
      if (!map.has(id) || used.has(id)) return null;
      used.add(id);
      grp.push(map.get(id));
    }
    resolved.push(grp);
  }
  return resolved;
}

function createInitialState(players, existingTotals = {}) {
  const deck = shuffle(createDecks(1, 0));
  const hands = {};
  const arranged = {};
  const roundScores = {};
  const totalScores = {};

  for (const p of players) {
    hands[p.id] = sortCards(deck.splice(0, 13));
    arranged[p.id] = null;
    roundScores[p.id] = 0;
    totalScores[p.id] = existingTotals[p.id] || 0;
  }

  return {
    gameId: 'hazari',
    players: players.map((p) => ({ id: p.id, name: p.name })),
    hands,
    arranged,
    phase: 'arrange', // arrange | round_over | match_over
    roundScores,
    totalScores,
    groupResults: null,
    winnerId: null,
    matchWinnerId: null,
  };
}

function resolveRound(state) {
  const groupResults = [];

  for (let g = 0; g < 4; g += 1) {
    const entries = state.players.map((p) => {
      const cards = state.arranged[p.id][g];
      return {
        playerId: p.id,
        name: p.name,
        cards,
        evaluation: evaluateGroup(cards),
      };
    });

    const totalPot = entries.reduce(
      (sum, e) => sum + e.cards.reduce((s, c) => s + hazariPoint(c), 0),
      0
    );

    entries.sort((a, b) => compareEvaluations(b.evaluation, a.evaluation));
    const winnerId = entries[0].playerId;
    state.roundScores[winnerId] += totalPot;

    groupResults.push({
      groupIndex: g,
      winnerId,
      pot: totalPot,
      entries,
    });
  }

  let topScore = -1;
  let winnerId = null;
  for (const p of state.players) {
    state.totalScores[p.id] += state.roundScores[p.id];
    if (state.totalScores[p.id] > topScore) {
      topScore = state.totalScores[p.id];
      winnerId = p.id;
    }
  }

  state.groupResults = groupResults;
  state.winnerId = winnerId;

  if (topScore >= TARGET_SCORE) {
    state.phase = 'match_over';
    state.matchWinnerId = winnerId;
  } else {
    state.phase = 'round_over';
  }
}

function handleAction(state, playerId, action) {
  if (state.phase === 'round_over' || state.phase === 'match_over') {
    if (action.type === 'next_round') {
      const totals = state.phase === 'match_over' ? {} : state.totalScores;
      return { ok: true, state: createInitialState(state.players, totals) };
    }
    return { ok: false, error: 'Round is already over' };
  }

  if (action.type === 'auto_arrange') {
    const groups = autoArrangeHand(state.hands[playerId]);
    state.arranged[playerId] = groups;
    if (state.players.every((p) => Boolean(state.arranged[p.id]))) {
      resolveRound(state);
    }
    return { ok: true, state };
  }

  if (action.type === 'submit_arrangement') {
    const resolved = resolveHazariGroups(state.hands[playerId], action.groups);
    if (!resolved) {
      return { ok: false, error: 'Provide 4 groups with sizes 3, 3, 3, 4' };
    }

    const ev1 = evaluateThreeCardGroup(resolved[0]);
    const ev2 = evaluateThreeCardGroup(resolved[1]);
    const ev3 = evaluateThreeCardGroup(resolved[2]);

    if (compareEvaluations(ev1, ev2) < 0 || compareEvaluations(ev2, ev3) < 0) {
      return {
        ok: false,
        error: 'Groups must be ordered strongest to weakest (Group 1 >= Group 2 >= Group 3)',
      };
    }

    state.arranged[playerId] = resolved;
    if (state.players.every((p) => Boolean(state.arranged[p.id]))) {
      resolveRound(state);
    }
    return { ok: true, state };
  }

  return { ok: false, error: `Unknown action: ${action.type}` };
}

function getClientView(state, playerId) {
  return {
    gameId: state.gameId,
    phase: state.phase,
    targetScore: TARGET_SCORE,
    myHand: state.hands[playerId] || [],
    myArranged: state.arranged[playerId] || null,
    suggestedArrangement:
      state.phase === 'arrange' ? autoArrangeHand(state.hands[playerId] || []) : null,
    players: state.players.map((p) => ({
      id: p.id,
      name: p.name,
      ready: Boolean(state.arranged[p.id]),
      roundScore: state.roundScores[p.id] || 0,
      totalScore: state.totalScores[p.id] || 0,
    })),
    groupResults: state.groupResults,
    revealedHands:
      state.phase === 'round_over' || state.phase === 'match_over'
        ? state.hands
        : null,
    winnerId: state.winnerId,
    matchWinnerId: state.matchWinnerId,
  };
}

module.exports = {
  id: 'hazari',
  minPlayers: 4,
  maxPlayers: 4,
  createInitialState,
  handleAction,
  getClientView,
  CATEGORY,
  evaluateThreeCardGroup,
  evaluateGroup,
  compareEvaluations,
  autoArrangeHand,
};
