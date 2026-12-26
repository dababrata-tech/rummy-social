const test = require('node:test');
const assert = require('node:assert/strict');

const indianRummy = require('../src/games/indianRummy');
const twentyNine = require('../src/games/twentyNine');
const RoomManager = require('../src/rooms');
const { registerVoiceSignaling } = require('../src/signaling');

function c(suit, rank, suffix = '0', isJoker = false) {
  return { id: `${suit}_${rank}_${suffix}`, suit, rank, deck: 0, isJoker };
}

test('Indian Rummy auto-detects valid declaration even when sent ungrouped', () => {
  const players = [
    { id: 'u1', name: 'A' },
    { id: 'u2', name: 'B' },
  ];
  const state = indianRummy.createInitialState(players);
  state.wildRank = 9;
  state.phase = 'discard';
  state.currentTurnIndex = 0;
  // Valid 13 cards + 1 finish card, sent in ONE ungrouped array
  const valid13 = [
    c('H', 2), c('H', 3), c('H', 4), c('H', 5), // pure seq (4)
    c('S', 10), c('S', 11), c('C', 9),          // impure seq with wild 9 (3)
    c('C', 8), c('D', 8), c('H', 8),            // set (3)
    c('S', 1), c('D', 1), c('C', 1),            // set (3)
  ];
  const finish = c('D', 13);
  state.hands.u1 = [...valid13, finish];
  // Loser actually grouped H2-H3-H4 and left D2, D3 open -> penalty should be 5!
  state.hands.u2 = [
    c('H', 2, '1'), c('H', 3, '1'), c('H', 4, '1'),
    c('D', 2, '1'), c('D', 3, '1'),
  ];
  const syncRes = indianRummy.handleAction(state, 'u2', {
    type: 'sync_groups',
    groups: [['H_2_1', 'H_3_1', 'H_4_1']],
  });
  assert.equal(syncRes.ok, true);
  assert.equal(syncRes.silent, true);

  const res = indianRummy.handleAction(state, 'u1', {
    type: 'declare',
    finishCardId: finish.id,
    groups: [valid13.map((x) => x.id)], // sent ALL in 1 ungrouped bucket!
  });
  assert.equal(res.ok, true);
  assert.equal(state.phase, 'round_over');
  assert.equal(state.winnerId, 'u1');
  assert.equal(state.roundScores.u1, 0);
  assert.equal(state.roundScores.u2, 5); // ONLY D2 + D3 counted!
});

test('Twenty-Nine (29) deck totals 28 card points + 1 last trick = 29', () => {
  const players = [
    { id: 'p0', name: 'A' },
    { id: 'p1', name: 'B' },
    { id: 'p2', name: 'C' },
    { id: 'p3', name: 'D' },
  ];
  const state = twentyNine.createInitialState(players);
  assert.equal(state.hands.p0.length, 4);
  assert.equal(state.reserve.p0.length, 4);

  const allCards = players.flatMap((p) => [...state.hands[p.id], ...state.reserve[p.id]]);
  assert.equal(allCards.length, 32);
  const sumPts = allCards.reduce((s, card) => s + twentyNine.cardPoints(card), 0);
  assert.equal(sumPts, 28);

  // Bid 17, others pass -> trump_select
  assert.equal(twentyNine.handleAction(state, 'p0', { type: 'bid', value: 17 }).ok, true);
  assert.equal(twentyNine.handleAction(state, 'p1', { type: 'pass' }).ok, true);
  assert.equal(twentyNine.handleAction(state, 'p2', { type: 'pass' }).ok, true);
  assert.equal(twentyNine.handleAction(state, 'p3', { type: 'pass' }).ok, true);
  assert.equal(state.phase, 'trump_select');
  assert.equal(state.bidderId, 'p0');

  // Select trump -> deals remaining 4 cards (8 each)
  assert.equal(twentyNine.handleAction(state, 'p0', { type: 'select_trump', suit: 'H' }).ok, true);
  assert.equal(state.phase, 'playing');
  assert.equal(state.hands.p0.length, 8);
  assert.equal(twentyNine.getClientView(state, 'p0').trumpSuit, 'H');
  assert.equal(twentyNine.getClientView(state, 'p1').trumpSuit, null); // hidden from opponents!
});

test('Voice signaling voice:join invokes ack even when client sends ({}, ack)', () => {
  const rm = new RoomManager();
  rm.createRoom({ gameId: 'indian_rummy', hostSocketId: 's1', hostPlayerId: 'u1', hostName: 'Host' });

  const handlers = {};
  const fakeSocket = {
    id: 's1',
    on(evt, fn) {
      handlers[evt] = fn;
    },
    to() {
      return { emit() {} };
    },
  };
  const fakeIo = {
    to() {
      return { emit() {} };
    },
  };

  registerVoiceSignaling(fakeIo, fakeSocket, rm);

  let ackResp = null;
  handlers['voice:join']({}, (resp) => {
    ackResp = resp;
  });
  assert.ok(ackResp, 'ack must be called when client sends ({}, ack)');
  assert.equal(ackResp.ok, true);
  assert.equal(ackResp.selfPeerId, 'u1');
});

test('Indian Rummy G (all-runs) declare doubles loser open-card penalty & 250 busts match', () => {
  const players = [
    { id: 'w', name: 'Winner' },
    { id: 'l', name: 'Loser' },
  ];
  const state = indianRummy.createInitialState(players, { w: 0, l: 230 });
  state.wildRank = 9;
  state.phase = 'discard';
  state.currentTurnIndex = 0;

  // All color runs (pure + impure, zero sets) => G declaration (x2)!
  const allRuns13 = [
    c('H', 2), c('H', 3), c('H', 4), c('H', 5),     // pure run (4)
    c('S', 6), c('S', 7), c('C', 9),                // impure run w/ wild 9 (3)
    c('D', 10), c('D', 11), c('D', 12),             // pure run (3)
    c('C', 2), c('C', 3), c('C', 4),                // pure run (3)
  ];
  const finish = c('S', 13);
  state.hands.w = [...allRuns13, finish];
  // Loser has NO pure sequence, only a SET (S8-H8-D8) + open K♠ (10) & 5♦ (5) => NO pure = 80, doubled (G) = 160!
  state.hands.l = [
    c('S', 8, '1'), c('H', 8, '1'), c('D', 8, '1'),
    c('S', 13, '1'), c('D', 5, '1'),
  ];
  assert.equal(
    indianRummy.handleAction(state, 'l', {
      type: 'sync_groups',
      groups: [['S_8_1', 'H_8_1', 'D_8_1']],
    }).ok,
    true
  );

  const res = indianRummy.handleAction(state, 'w', {
    type: 'declare',
    finishCardId: finish.id,
    groups: [
      allRuns13.slice(0, 4).map((x) => x.id),
      allRuns13.slice(4, 7).map((x) => x.id),
      allRuns13.slice(7, 10).map((x) => x.id),
      allRuns13.slice(10, 13).map((x) => x.id),
    ],
  });
  assert.equal(res.ok, true);
  assert.equal(state.isGDeclare, true);
  assert.equal(state.roundScores.w, 0);
  assert.equal(state.roundScores.l, 160); // NO pure => 80 * 2 (G) = 160!
  assert.equal(state.totalScores.l, 390); // 230 + 160 = 390 >= 250 -> match_over!
  assert.equal(state.declarationInfo.revealedGroupMeta.l.hasPure, false);
  assert.equal(state.phase, 'match_over');
  assert.deepEqual(state.bustedPlayerIds, ['l']);
  assert.equal(state.matchWinnerId, 'w');
  assert.ok(state.declarationInfo.revealedHands.l.length === 5);
  assert.ok(Array.isArray(state.declarationInfo.revealedGroups.l));
  assert.ok(state.declarationInfo.revealedGroups.l.length >= 2);
  const loserView = indianRummy.getClientView(state, 'l');
  assert.ok(loserView.revealedGroups && Array.isArray(loserView.revealedGroups.l));
  assert.ok(Array.isArray(loserView.revealedGroups.w));
});

test('Indian Rummy scores losers STRICTLY by their exact arranged groups (even if wrong/ungrouped)', () => {
  const players = [
    { id: 'w', name: 'Winner' },
    { id: 'l', name: 'Loser' },
  ];
  const state = indianRummy.createInitialState(players);
  state.wildRank = 7;
  state.phase = 'discard';
  state.currentTurnIndex = 0;

  const valid13 = [
    c('H', 2), c('H', 3), c('H', 4),
    c('S', 4), c('D', 7), c('S', 6),
    c('C', 8), c('D', 8), c('H', 8),
    c('S', 1), c('D', 1), c('C', 1), c('H', 1),
  ];
  const finish = c('C', 13);
  state.hands.w = [...valid13, finish];

  // Case 1: Loser grouped a pure sequence (2D-3D-4D) + impure (6D-7H(wild)-8D) and left 2S + 7H(wild) open => MUST score 2!
  state.hands.l = [
    c('D', 2, '1'), c('D', 3, '1'), c('D', 4, '1'),
    c('D', 6, '1'), c('H', 7, '1'), c('D', 8, '1'),
    c('S', 2, '1'), c('H', 7, '2'),
  ];
  indianRummy.handleAction(state, 'l', {
    type: 'sync_groups',
    groups: [
      ['D_2_1', 'D_3_1', 'D_4_1'],
      ['D_6_1', 'H_7_1', 'D_8_1'],
    ],
  });
  indianRummy.handleAction(state, 'w', {
    type: 'declare',
    finishCardId: finish.id,
    groups: [valid13.slice(0, 3).map((x) => x.id), valid13.slice(3, 6).map((x) => x.id), valid13.slice(6, 9).map((x) => x.id), valid13.slice(9, 13).map((x) => x.id)],
  });
  assert.equal(state.roundScores.l, 2);
  const wView = indianRummy.getClientView(state, 'w');
  assert.equal(wView.revealedGroups.l.length, 3);
  assert.deepEqual(wView.revealedGroups.l[0].map((x) => x.id), ['D_2_1', 'D_3_1', 'D_4_1']);
  assert.deepEqual(wView.revealedGroups.l[1].map((x) => x.id), ['D_6_1', 'H_7_1', 'D_8_1']);
  assert.deepEqual(wView.revealedGroups.l[2].map((x) => x.id), ['S_2_1', 'H_7_2']);

  // Case 2: Loser put valid sequence INSIDE a WRONG 4-card group [2D-3D-4D-9C] -> NO valid pure sequence => MUST score 80!
  const state2 = indianRummy.createInitialState(players);
  state2.wildRank = 7;
  state2.phase = 'discard';
  state2.currentTurnIndex = 0;
  state2.hands.w = [...valid13, finish];
  state2.hands.l = [c('D', 2, '1'), c('D', 3, '1'), c('D', 4, '1'), c('C', 9, '1')];
  indianRummy.handleAction(state2, 'l', {
    type: 'sync_groups',
    groups: [['D_2_1', 'D_3_1', 'D_4_1', 'C_9_1']],
  });
  indianRummy.handleAction(state2, 'w', {
    type: 'declare',
    finishCardId: finish.id,
    groups: [valid13.slice(0, 3).map((x) => x.id), valid13.slice(3, 6).map((x) => x.id), valid13.slice(6, 9).map((x) => x.id), valid13.slice(9, 13).map((x) => x.id)],
  });
  assert.equal(state2.roundScores.l, 80); // NO valid pure sequence => 80!
  assert.equal(state2.declarationInfo.revealedGroupMeta.l.hasPure, false);
  assert.equal(state2.declarationInfo.revealedGroups.l.length, 1);

  // Case 3: Loser did NOT group a valid sequence at all -> NO valid pure sequence => MUST score 80!
  const state3 = indianRummy.createInitialState(players);
  state3.wildRank = 7;
  state3.phase = 'discard';
  state3.currentTurnIndex = 0;
  state3.hands.w = [...valid13, finish];
  state3.hands.l = [c('D', 2, '1'), c('D', 3, '1'), c('D', 4, '1')];
  indianRummy.handleAction(state3, 'w', {
    type: 'declare',
    finishCardId: finish.id,
    groups: [valid13.slice(0, 3).map((x) => x.id), valid13.slice(3, 6).map((x) => x.id), valid13.slice(6, 9).map((x) => x.id), valid13.slice(9, 13).map((x) => x.id)],
  });
  assert.equal(state3.roundScores.l, 80); // Ungrouped => no pure => 80!
  assert.equal(state3.declarationInfo.revealedGroupMeta.l.hasPure, false);

  // Case 4: Loser HAS a valid Pure Sequence + a WRONG 4-card group [S2-S3-S4-C9] -> ONLY wrong group points (2+3+4+9 = 18)!
  const state4 = indianRummy.createInitialState(players);
  state4.wildRank = 7;
  state4.phase = 'discard';
  state4.currentTurnIndex = 0;
  state4.hands.w = [...valid13, finish];
  state4.hands.l = [
    c('D', 2, '1'), c('D', 3, '1'), c('D', 4, '1'),
    c('S', 2, '1'), c('S', 3, '1'), c('S', 4, '1'), c('C', 9, '1'),
  ];
  indianRummy.handleAction(state4, 'l', {
    type: 'sync_groups',
    groups: [
      ['D_2_1', 'D_3_1', 'D_4_1'],
      ['S_2_1', 'S_3_1', 'S_4_1', 'C_9_1'],
    ],
  });
  indianRummy.handleAction(state4, 'w', {
    type: 'declare',
    finishCardId: finish.id,
    groups: [valid13.slice(0, 3).map((x) => x.id), valid13.slice(3, 6).map((x) => x.id), valid13.slice(6, 9).map((x) => x.id), valid13.slice(9, 13).map((x) => x.id)],
  });
  assert.equal(state4.roundScores.l, 18); // Pure exists => ONLY wrong group counts!
  assert.equal(state4.declarationInfo.revealedGroupMeta.l.hasPure, true);
});
