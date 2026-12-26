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

function autoPartitionHand(hand, wildRank) {
  // Heuristic partitioner: prioritizes pure sequences, then impure sequences, then sets.
  const remaining = [...hand];
  const groups = [];

  function tryPickPureRuns(list) {
    const picked = [];
    const bySuit = new Map();
    for (const c of list) {
      if (c.isJoker) continue;
      if (!bySuit.has(c.suit)) bySuit.set(c.suit, []);
      bySuit.get(c.suit).push(c);
    }
    for (const suitCards of bySuit.values()) {
      suitCards.sort((a, b) => a.rank - b.rank);
      const uniqueByRank = [];
      const seen = new Set();
      for (const c of suitCards) {
        if (!seen.has(c.rank)) {
          seen.add(c.rank);
          uniqueByRank.push(c);
        }
      }
      let i = 0;
      while (i < uniqueByRank.length) {
        let j = i;
        while (j + 1 < uniqueByRank.length && uniqueByRank[j + 1].rank === uniqueByRank[j].rank + 1) {
          j += 1;
        }
        const runLen = j - i + 1;
        if (runLen >= 3) {
          picked.push(uniqueByRank.slice(i, j + 1));
        }
        i = j + 1;
      }
      // Also check Q-K-A if Ace wasn't used
      const hasA = uniqueByRank.find((c) => c.rank === 1);
      const hasQ = uniqueByRank.find((c) => c.rank === 12);
      const hasK = uniqueByRank.find((c) => c.rank === 13);
      if (hasA && hasQ && hasK) {
        const usedIds = new Set(picked.flat().map((c) => c.id));
        if (!usedIds.has(hasA.id) && !usedIds.has(hasQ.id) && !usedIds.has(hasK.id)) {
          picked.push([hasQ, hasK, hasA]);
        }
      }
    }
    return picked;
  }

  function removeUsed(list, usedGroups) {
    const used = new Set(usedGroups.flat().map((c) => c.id));
    return list.filter((c) => !used.has(c.id));
  }

  // 1. Pure sequences (avoid pulling wild jokers out unless needed for pure)
  const pureRuns = tryPickPureRuns(remaining);
  for (const run of pureRuns) {
    if (isPureSequence(run)) groups.push(run);
  }
  let pool = removeUsed(remaining, groups);

  // Separate jokers for impure sequences & sets
  const jokers = pool.filter((c) => isWildOrPrintedJoker(c, wildRank));
  let normals = pool.filter((c) => !isWildOrPrintedJoker(c, wildRank));

  // 2. If we have < 2 sequences, try making impure sequence using 1 joker
  const countSequences = () =>
    groups.filter((g) => isPureSequence(g) || isImpureSequence(g, wildRank)).length;

  while (jokers.length > 0 && countSequences() < 2) {
    let made = false;
    const bySuit = new Map();
    for (const c of normals) {
      if (!bySuit.has(c.suit)) bySuit.set(c.suit, []);
      bySuit.get(c.suit).push(c);
    }
    for (const suitCards of bySuit.values()) {
      suitCards.sort((a, b) => a.rank - b.rank);
      for (let i = 0; i < suitCards.length - 1; i += 1) {
        const a = suitCards[i];
        const b = suitCards[i + 1];
        const diff = b.rank - a.rank;
        if (diff === 1 || diff === 2) {
          const jk = jokers.shift();
          const grp = [a, b, jk];
          if (isImpureSequence(grp, wildRank)) {
            groups.push(grp);
            const used = new Set([a.id, b.id]);
            normals = normals.filter((c) => !used.has(c.id));
            made = true;
            break;
          }
          jokers.unshift(jk);
        }
      }
      if (made) break;
    }
    if (!made) break;
  }

  // 3. Sets (3-4 same rank, different suits)
  const byRank = new Map();
  for (const c of normals) {
    if (!byRank.has(c.rank)) byRank.set(c.rank, []);
    byRank.get(c.rank).push(c);
  }
  for (const list of byRank.values()) {
    const uniqueSuits = [];
    const seenSuits = new Set();
    for (const c of list) {
      if (!seenSuits.has(c.suit)) {
        seenSuits.add(c.suit);
        uniqueSuits.push(c);
      }
    }
    if (uniqueSuits.length >= 3) {
      const setGrp = uniqueSuits.slice(0, 4);
      groups.push(setGrp);
      const used = new Set(setGrp.map((c) => c.id));
      normals = normals.filter((c) => !used.has(c.id));
    } else if (uniqueSuits.length === 2 && jokers.length > 0 && countSequences() >= 2) {
      const jk = jokers.shift();
      const setGrp = [...uniqueSuits, jk];
      groups.push(setGrp);
      const used = new Set(uniqueSuits.map((c) => c.id));
      normals = normals.filter((c) => !used.has(c.id));
    }
  }

  // 4. Attach leftover jokers to valid groups if possible, or leftover group
  const leftover = [...normals, ...jokers];
  if (leftover.length > 0) {
    groups.push(leftover);
  }

  return groups;
}

const MATCH_BUST_SCORE = 250;

function isAllRunsDeclare(groups, wildRank) {
  if (!Array.isArray(groups) || groups.length < 2) return false;
  let hasPure = false;
  for (const g of groups) {
    const type = classifyGroup(g, wildRank);
    if (type === 'pure_sequence') {
      hasPure = true;
    } else if (type !== 'impure_sequence') {
      return false; // sets or invalid disqualify "G" (color-run only)
    }
  }
  return hasPure;
}

function resolvePlayerSavedGroups(hand, savedGroupIds) {
  if (!Array.isArray(savedGroupIds) || savedGroupIds.length === 0) {
    return {
      groups: hand.length > 0 ? [[...hand]] : [],
      ungroupedIndex: hand.length > 0 ? 0 : -1,
    };
  }
  const map = new Map(hand.map((c) => [c.id, c]));
  const used = new Set();
  const resolved = [];

  for (const ids of savedGroupIds) {
    if (!Array.isArray(ids) || ids.length === 0) continue;
    const grp = [];
    for (const id of ids) {
      if (map.has(id) && !used.has(id)) {
        used.add(id);
        grp.push(map.get(id));
      }
    }
    if (grp.length > 0) resolved.push(grp);
  }

  const leftovers = hand.filter((c) => !used.has(c.id));
  let ungroupedIndex = -1;
  if (leftovers.length > 0) {
    ungroupedIndex = resolved.length;
    resolved.push(leftovers);
  }
  return { groups: resolved, ungroupedIndex };
}

function evaluateResolvedGroups(groups, wildRank, ungroupedIndex = -1) {
  const types = [];
  const points = [];
  let totalInvalidPoints = 0;

  for (let i = 0; i < groups.length; i += 1) {
    const g = groups[i];
    if (i === ungroupedIndex) {
      const pts = g.reduce((sum, c) => sum + indianRummyPoint(c, wildRank), 0);
      types.push('ungrouped');
      points.push(pts);
      totalInvalidPoints += pts;
    } else {
      const t = classifyGroup(g, wildRank);
      if (t === 'pure_sequence') {
        types.push('pure');
        points.push(0);
      } else if (t === 'impure_sequence') {
        types.push('impure');
        points.push(0);
      } else if (t === 'set') {
        types.push('set');
        points.push(0);
      } else {
        const pts = g.reduce((sum, c) => sum + indianRummyPoint(c, wildRank), 0);
        types.push('invalid');
        points.push(pts);
        totalInvalidPoints += pts;
      }
    }
  }
  const hasPure = types.includes('pure');
  return { types, points, totalInvalidPoints, hasPure };
}

function sanitizeGroupIds(hand, rawGroups) {
  if (!Array.isArray(rawGroups)) return [];
  const validIds = new Set(hand.map((c) => c.id));
  const used = new Set();
  const sanitized = [];

  for (const grp of rawGroups.slice(0, 15)) {
    if (!Array.isArray(grp)) continue;
    const clean = [];
    for (const rawId of grp) {
      const id = typeof rawId === 'string' ? rawId : '';
      if (id && validIds.has(id) && !used.has(id)) {
        used.add(id);
        clean.push(id);
      }
    }
    if (clean.length > 0) sanitized.push(clean);
  }
  return sanitized;
}

function calculateExactGroupsPenalty(groups, wildRank, { multiplier = 1, ungroupedIndex = -1 } = {}) {
  const evalRes = evaluateResolvedGroups(groups, wildRank, ungroupedIndex);
  const base = evalRes.hasPure ? Math.min(80, evalRes.totalInvalidPoints) : 80;
  return base * multiplier;
}

function calculateLoserPenalty(groups, hand, wildRank, { multiplier = 1 } = {}) {
  // Strictly score ONLY from the player's actual arranged groups (never auto-optimize!).
  const effectiveGroups =
    Array.isArray(groups) && groups.length > 0
      ? groups
      : hand.length > 0
        ? [hand]
        : [];
  return calculateExactGroupsPenalty(effectiveGroups, wildRank, { multiplier });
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
    playerGroups: {},
    bustScore: MATCH_BUST_SCORE,
    winnerId: null,
    matchWinnerId: null,
    bustedPlayerIds: [],
    isGDeclare: false,
    lastAction: null,
    declarationInfo: null,
  };
}

function finishRound(state, winnerId, reason, declaredGroupsByPlayer = {}, { isGDeclare = false } = {}) {
  state.winnerId = winnerId;
  state.isGDeclare = Boolean(isGDeclare);
  const multiplier = isGDeclare ? 2 : 1;

  const revealedGroups = {};
  const revealedGroupMeta = {};
  const savedMap = state.playerGroups || {};
  for (const p of state.players) {
    const hand = state.hands[p.id] || [];
    if (p.id === winnerId) {
      state.roundScores[p.id] = 0;
      const winResolved = declaredGroupsByPlayer[p.id]
        ? { groups: declaredGroupsByPlayer[p.id], ungroupedIndex: -1 }
        : resolvePlayerSavedGroups(hand, savedMap[p.id]);
      revealedGroups[p.id] = winResolved.groups;
      const meta = evaluateResolvedGroups(winResolved.groups, state.wildRank, winResolved.ungroupedIndex);
      revealedGroupMeta[p.id] = { types: meta.types, points: meta.points, hasPure: meta.hasPure };
    } else if (state.dropped[p.id]) {
      // Dropped players keep their fixed drop/wrong-show penalty,
      // and everyone sees the exact groups they had arranged.
      const resolved = resolvePlayerSavedGroups(hand, savedMap[p.id]);
      revealedGroups[p.id] = resolved.groups;
      const meta = evaluateResolvedGroups(resolved.groups, state.wildRank, resolved.ungroupedIndex);
      revealedGroupMeta[p.id] = { types: meta.types, points: meta.points, hasPure: meta.hasPure };
    } else {
      // STRICT RULE:
      // 1) Losers are evaluated ONLY on the exact groups they arranged (even if wrong/ungrouped).
      // 2) Without at least 1 valid Pure Sequence in their groups, penalty = 80.
      // 3) With at least 1 valid Pure Sequence, penalty = open/invalid cards only (capped at 80).
      // 4) Winner G-declare doubles (×2) the penalty.
      const resolved = resolvePlayerSavedGroups(hand, savedMap[p.id]);
      const meta = evaluateResolvedGroups(resolved.groups, state.wildRank, resolved.ungroupedIndex);
      revealedGroups[p.id] = resolved.groups;
      revealedGroupMeta[p.id] = { types: meta.types, points: meta.points, hasPure: meta.hasPure };
      const basePenalty = meta.hasPure ? Math.min(80, meta.totalInvalidPoints) : 80;
      state.roundScores[p.id] = basePenalty * multiplier;
    }
    state.totalScores[p.id] += state.roundScores[p.id];
  }

  // Check 250-point match bust rule: first to >= 250 LOSES; lowest score WINS match
  const bustedIds = state.players
    .filter((p) => (state.totalScores[p.id] || 0) >= MATCH_BUST_SCORE)
    .map((p) => p.id);

  if (bustedIds.length > 0) {
    state.phase = 'match_over';
    state.bustedPlayerIds = bustedIds;
    const sorted = [...state.players].sort(
      (a, b) => (state.totalScores[a.id] || 0) - (state.totalScores[b.id] || 0)
    );
    state.matchWinnerId = sorted[0].id;
  } else {
    state.phase = 'round_over';
    state.bustedPlayerIds = [];
    state.matchWinnerId = null;
  }

  state.declarationInfo = {
    winnerId,
    reason,
    isGDeclare: state.isGDeclare,
    multiplier,
    revealedHands: { ...state.hands },
    revealedGroups,
    revealedGroupMeta,
  };
}

function handleAction(state, playerId, action) {
  if (state.phase === 'round_over' || state.phase === 'match_over') {
    if (action.type === 'next_round') {
      const totals = state.phase === 'match_over' ? {} : state.totalScores;
      return { ok: true, state: createInitialState(state.players, totals) };
    }
    return { ok: false, error: 'Round is already over' };
  }

  // Non-turn silent sync so every player's exact arranged groups are always stored server-side.
  if (action.type === 'sync_groups') {
    if (state.dropped[playerId]) {
      return { ok: false, error: 'You have already dropped' };
    }
    const hand = state.hands[playerId] || [];
    if (!state.playerGroups) state.playerGroups = {};
    state.playerGroups[playerId] = sanitizeGroupIds(hand, action.groups);
    return { ok: true, state, silent: true };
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

    let result = validateDeclaration(resolvedGroups, state.wildRank);
    let winningGroups = resolvedGroups;
    if (!result.valid) {
      // Auto-detect valid grouping even if user didn't drag every card into a group box!
      const autoGroups = autoPartitionHand(hand, state.wildRank);
      const autoResult = validateDeclaration(autoGroups, state.wildRank);
      if (autoResult.valid) {
        result = autoResult;
        winningGroups = autoGroups;
      }
    }

    if (result.valid) {
      const isG = isAllRunsDeclare(winningGroups, state.wildRank);
      state.openDeck.push(finishCard);
      state.lastAction = { playerId, type: 'declare', valid: true, isGDeclare: isG };
      finishRound(
        state,
        playerId,
        isG ? 'g_declare' : 'valid_declare',
        { [playerId]: winningGroups },
        { isGDeclare: isG }
      );
      return { ok: true, state };
    }

    // Wrong show penalty: 80 points & player is dropped from this round
    // Save their attempted groups so everyone sees what they submitted.
    if (!state.playerGroups) state.playerGroups = {};
    state.playerGroups[playerId] = resolvedGroups.map((g) => g.map((c) => c.id));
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
    matchWinnerId: state.matchWinnerId,
    bustScore: MATCH_BUST_SCORE,
    bustedPlayerIds: state.bustedPlayerIds || [],
    isGDeclare: Boolean(state.isGDeclare),
    revealedHands:
      state.phase === 'round_over' || state.phase === 'match_over'
        ? state.hands
        : null,
    revealedGroups:
      state.phase === 'round_over' || state.phase === 'match_over'
        ? (state.declarationInfo ? state.declarationInfo.revealedGroups : null)
        : null,
    revealedGroupMeta:
      state.phase === 'round_over' || state.phase === 'match_over'
        ? (state.declarationInfo ? state.declarationInfo.revealedGroupMeta : null)
        : null,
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
  calculateExactGroupsPenalty,
  resolvePlayerSavedGroups,
  autoPartitionHand,
  isAllRunsDeclare,
  MATCH_BUST_SCORE,
};
