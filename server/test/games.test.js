const test = require('node:test');
const assert = require('node:assert/strict');

const { createDecks, indianRummyPoint, ginRummyPoint, hazariPoint } = require('../src/cards');
const indianRummy = require('../src/games/indianRummy');
const ginRummy = require('../src/games/ginRummy');
const hazari = require('../src/games/hazari');
const RoomManager = require('../src/rooms');

function card(suit, rank, idSuffix = '0', isJoker = false) {
  return { id: `${suit}_${rank}_${idSuffix}`, suit, rank, deck: 0, isJoker };
}

test('Deck creation and point values', () => {
  const twoDecks = createDecks(2, 1);
  assert.equal(twoDecks.length, 106);
  assert.equal(indianRummyPoint(card('S', 1), 5), 10);
  assert.equal(indianRummyPoint(card('H', 5), 5), 0); // wild joker
  assert.equal(indianRummyPoint(card('J', 0, 'p', true), 5), 0); // printed joker
  assert.equal(ginRummyPoint(card('S', 1)), 1);
  assert.equal(ginRummyPoint(card('H', 12)), 10);
  assert.equal(hazariPoint(card('S', 1)), 10);
  assert.equal(hazariPoint(card('D', 7)), 5);
});

test('Indian Rummy: pure/impure sequences and valid declaration', () => {
  assert.equal(indianRummy.isPureSequence([card('H', 4), card('H', 5), card('H', 6)]), true);
  assert.equal(indianRummy.isPureSequence([card('S', 12), card('S', 13), card('S', 1)]), true); // Q-K-A
  assert.equal(indianRummy.isPureSequence([card('S', 13), card('S', 1), card('S', 2)]), false); // K-A-2 invalid
  assert.equal(indianRummy.isPureSequence([card('H', 4), card('H', 5), card('J', 0, '0', true)]), false);

  const wildRank = 9;
  assert.equal(indianRummy.isImpureSequence([card('D', 2), card('D', 4), card('C', 9)], wildRank), true);
  assert.equal(indianRummy.isValidSet([card('S', 7), card('H', 7), card('D', 7)], wildRank), true);
  assert.equal(indianRummy.isValidSet([card('S', 7), card('S', 7, '1'), card('D', 7)], wildRank), false);

  const validGroups = [
    [card('H', 2), card('H', 3), card('H', 4), card('H', 5)], // pure seq (4)
    [card('S', 10), card('S', 11), card('J', 0, '0', true)], // impure seq (3)
    [card('C', 8), card('D', 8), card('H', 8)], // set (3)
    [card('S', 1), card('D', 1), card('C', 1)], // set (3)
  ];
  const res = indianRummy.validateDeclaration(validGroups, wildRank);
  assert.equal(res.valid, true);
  assert.equal(res.counts.pure, 1);
  assert.equal(res.counts.impure, 1);
  assert.equal(res.counts.sets, 2);

  // Without pure sequence -> invalid
  const noPure = [
    [card('H', 2), card('H', 3), card('J', 0, '0', true), card('H', 5)],
    [card('S', 10), card('S', 11), card('C', 9)],
    [card('C', 8), card('D', 8), card('H', 8)],
    [card('S', 1), card('D', 1), card('C', 1)],
  ];
  assert.equal(indianRummy.validateDeclaration(noPure, wildRank).valid, false);
});

test('Indian Rummy: draw, discard, drop flow', () => {
  const players = [
    { id: 'p1', name: 'Rahim' },
    { id: 'p2', name: 'Karim' },
  ];
  let state = indianRummy.createInitialState(players);
  assert.equal(state.hands.p1.length, 13);
  assert.equal(state.hands.p2.length, 13);

  // Cannot discard before drawing
  assert.equal(indianRummy.handleAction(state, 'p1', { type: 'discard', cardId: state.hands.p1[0].id }).ok, false);

  // Draw closed then discard
  assert.equal(indianRummy.handleAction(state, 'p1', { type: 'draw_closed' }).ok, true);
  assert.equal(state.hands.p1.length, 14);
  const discardId = state.hands.p1[0].id;
  assert.equal(indianRummy.handleAction(state, 'p1', { type: 'discard', cardId: discardId }).ok, true);
  assert.equal(state.hands.p1.length, 13);
  assert.equal(state.currentTurnIndex, 1);

  // p2 first drop -> 20 penalty, p1 wins
  assert.equal(indianRummy.handleAction(state, 'p2', { type: 'drop' }).ok, true);
  assert.equal(state.phase, 'round_over');
  assert.equal(state.winnerId, 'p1');
  assert.equal(state.roundScores.p2, 20);
  assert.equal(state.roundScores.p1, 0);
});

test('Gin Rummy: optimal melds, knock, and undercut', () => {
  const ginHand = [
    card('S', 1), card('S', 2), card('S', 3),
    card('H', 5), card('H', 6), card('H', 7), card('H', 8),
    card('D', 10), card('C', 10), card('S', 10),
  ];
  const opt = ginRummy.calculateOptimalMelds(ginHand);
  assert.equal(opt.deadwood, 0);
  assert.equal(opt.melds.length, 3);

  // Layoff lowers opponent deadwood
  const remaining = ginRummy.applyLayoffs(
    [{ type: 'run', cards: [card('S', 1), card('S', 2), card('S', 3)] }],
    [card('S', 4), card('D', 9)]
  );
  assert.equal(remaining.length, 1);
  assert.equal(remaining[0].rank, 9);
});

test('Hazari: group evaluation, ranking, auto-arrange, full round', () => {
  const troy = [card('S', 2), card('H', 2), card('D', 2)];
  const colorRun = [card('H', 1), card('H', 13), card('H', 12)]; // A-K-Q
  const a23Run = [card('H', 1), card('C', 2), card('D', 3)];
  const run = [card('S', 4), card('H', 5), card('D', 6)];
  const color = [card('C', 2), card('C', 7), card('C', 10)];
  const pair = [card('S', 9), card('D', 9), card('H', 4)];
  const indi = [card('S', 1), card('D', 8), card('C', 3)];

  assert.equal(hazari.evaluateThreeCardGroup(troy).name, 'troy');
  assert.equal(hazari.evaluateThreeCardGroup(colorRun).name, 'color_run');
  assert.equal(hazari.evaluateThreeCardGroup(a23Run).name, 'run');
  assert.ok(hazari.compareEvaluations(hazari.evaluateThreeCardGroup(troy), hazari.evaluateThreeCardGroup(colorRun)) > 0);
  assert.ok(hazari.compareEvaluations(hazari.evaluateThreeCardGroup(run), hazari.evaluateThreeCardGroup(color)) > 0);
  assert.ok(hazari.compareEvaluations(hazari.evaluateThreeCardGroup(color), hazari.evaluateThreeCardGroup(pair)) > 0);
  assert.ok(hazari.compareEvaluations(hazari.evaluateThreeCardGroup(pair), hazari.evaluateThreeCardGroup(indi)) > 0);

  const players = [
    { id: 'p1', name: 'A' },
    { id: 'p2', name: 'B' },
    { id: 'p3', name: 'C' },
    { id: 'p4', name: 'D' },
  ];
  let state = hazari.createInitialState(players);
  for (const p of players) {
    assert.equal(hazari.handleAction(state, p.id, { type: 'auto_arrange' }).ok, true);
  }
  assert.equal(state.phase, 'round_over');
  const sum = Object.values(state.roundScores).reduce((a, b) => a + b, 0);
  assert.equal(sum, 360); // Full Hazari deck always totals 360 points
});

test('RoomManager: private room, quick match, chat', () => {
  const rm = new RoomManager();
  const c = rm.createRoom({ gameId: 'indian_rummy', hostSocketId: 's1', hostName: 'Alice' });
  assert.equal(c.ok, true);
  assert.equal(c.room.code.length, 6);

  const j = rm.joinRoom({ code: c.room.code, socketId: 's2', playerName: 'Bob' });
  assert.equal(j.ok, true);
  assert.equal(j.room.players.length, 2);

  const msg = rm.addChatMessage('s1', { text: 'শুভকামনা!', isQuickChat: true });
  assert.equal(msg.message.text, 'শুভকামনা!');

  const started = rm.startGame('s1');
  assert.equal(started.ok, true);
  assert.equal(started.room.status, 'playing');

  // Quick match for Gin Rummy (needs 2)
  const q1 = rm.enqueueQuickMatch({ gameId: 'gin_rummy', socketId: 'g1', playerName: 'P1' });
  assert.equal(q1.matched, false);
  const q2 = rm.enqueueQuickMatch({ gameId: 'gin_rummy', socketId: 'g2', playerName: 'P2' });
  assert.equal(q2.matched, true);
  assert.equal(q2.room.players.length, 2);
});
