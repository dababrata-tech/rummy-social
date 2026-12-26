import 'package:flutter_test/flutter_test.dart';
import 'package:rummy/models/card_model.dart';
import 'package:rummy/offline/gin_rummy_engine.dart';
import 'package:rummy/offline/hazari_engine.dart';
import 'package:rummy/offline/indian_rummy_engine.dart';
import 'package:rummy/offline/twenty_nine_engine.dart';

void main() {
  test('Offline Indian Rummy scores human loser strictly by synced groups', () {
    final engine = OfflineIndianRummyEngine();
    engine.startNewGame(const [
      OfflinePlayerInfo(id: 'b1', name: 'Bot', isBot: true),
      OfflinePlayerInfo(id: 'me', name: 'You'),
    ]);
    engine.wildRank = 7;
    engine.hands['me'] = [
      const PlayingCardModel(id: 'D_2', suit: 'D', rank: 2, isJoker: false),
      const PlayingCardModel(id: 'D_3', suit: 'D', rank: 3, isJoker: false),
      const PlayingCardModel(id: 'D_4', suit: 'D', rank: 4, isJoker: false),
      const PlayingCardModel(id: 'C_9', suit: 'C', rank: 9, isJoker: false),
    ];
    engine.hands['b1'] = [
      const PlayingCardModel(id: 'H_2', suit: 'H', rank: 2, isJoker: false),
      const PlayingCardModel(id: 'H_3', suit: 'H', rank: 3, isJoker: false),
      const PlayingCardModel(id: 'H_4', suit: 'H', rank: 4, isJoker: false),
      const PlayingCardModel(id: 'S_4', suit: 'S', rank: 4, isJoker: false),
      const PlayingCardModel(id: 'D_7', suit: 'D', rank: 7, isJoker: false),
      const PlayingCardModel(id: 'S_6', suit: 'S', rank: 6, isJoker: false),
      const PlayingCardModel(id: 'C_8', suit: 'C', rank: 8, isJoker: false),
      const PlayingCardModel(id: 'D_8', suit: 'D', rank: 8, isJoker: false),
      const PlayingCardModel(id: 'H_8', suit: 'H', rank: 8, isJoker: false),
      const PlayingCardModel(id: 'S_1', suit: 'S', rank: 1, isJoker: false),
      const PlayingCardModel(id: 'D_1', suit: 'D', rank: 1, isJoker: false),
      const PlayingCardModel(id: 'C_1', suit: 'C', rank: 1, isJoker: false),
      const PlayingCardModel(id: 'H_1', suit: 'H', rank: 1, isJoker: false),
      const PlayingCardModel(id: 'C_13', suit: 'C', rank: 13, isJoker: false),
    ];
    engine.phase = 'discard';
    engine.currentTurnIndex = 0;

    // Human put valid 2D-3D-4D inside WRONG 4-card group [2D,3D,4D,9C] => NO valid Pure Sequence => 80!
    final syncRes = engine.handleAction('me', {
      'type': 'sync_groups',
      'groups': [
        ['D_2', 'D_3', 'D_4', 'C_9'],
      ],
    });
    expect(syncRes['ok'], true);
    expect(syncRes['silent'], true);

    engine.handleAction('b1', {
      'type': 'declare',
      'finishCardId': 'C_13',
      'groups': [
        ['H_2', 'H_3', 'H_4'],
        ['S_4', 'D_7', 'S_6'],
        ['C_8', 'D_8', 'H_8'],
        ['S_1', 'D_1', 'C_1', 'H_1'],
      ],
    });
    expect(engine.phase, 'round_over');
    expect(engine.roundScores['me'], 80);
    expect(engine.lastRevealedGroupMeta['me']!['hasPure'], false);
    expect(engine.lastRevealedGroups['me']!.length, 1);
    expect(engine.lastRevealedGroups['me']!.first.length, 4);
  });

  test('Offline Indian Rummy supports draw, discard, and smart bot turns', () {
    final engine = OfflineIndianRummyEngine();
    engine.startNewGame(const [
      OfflinePlayerInfo(id: 'me', name: 'You'),
      OfflinePlayerInfo(id: 'b1', name: 'Bot 1', isBot: true),
    ]);
    expect(engine.hands['me']!.length, 13);
    expect(engine.handleAction('me', {'type': 'draw_closed'})['ok'], true);
    expect(engine.hands['me']!.length, 14);
    expect(engine.handleAction('me', {'type': 'discard', 'cardId': engine.hands['me']!.first.id})['ok'], true);
    expect(engine.isCurrentTurnBot, true);

    engine.performBotStep(); // draw
    engine.performBotStep(); // discard/declare
    expect(engine.phase == 'draw' || engine.phase == 'round_over', true);
  });

  test('Offline Gin Rummy handles pass, draw, discard, and bot step', () {
    final engine = OfflineGinRummyEngine();
    engine.startNewGame(const [
      OfflinePlayerInfo(id: 'me', name: 'You'),
      OfflinePlayerInfo(id: 'b1', name: 'Bot 1', isBot: true),
    ]);
    expect(engine.hands['me']!.length, 10);
    expect(engine.handleAction('me', {'type': 'pass'})['ok'], true);
    expect(engine.isCurrentTurnBot, true);
    engine.performBotStep();
    expect(engine.phase == 'draw' || engine.phase == 'discard', true);
  });

  test('Offline Hazari round with 3 smart bots totals 360 points', () {
    final engine = OfflineHazariEngine();
    engine.startNewGame(const [
      OfflinePlayerInfo(id: 'me', name: 'You'),
      OfflinePlayerInfo(id: 'b1', name: 'Bot 1', isBot: true),
      OfflinePlayerInfo(id: 'b2', name: 'Bot 2', isBot: true),
      OfflinePlayerInfo(id: 'b3', name: 'Bot 3', isBot: true),
    ]);
    expect(engine.handleAction('me', {'type': 'auto_arrange'})['ok'], true);
    expect(engine.phase, 'round_over');
    final sum = engine.roundScores.values.fold<int>(0, (a, b) => a + b);
    expect(sum, 360);
  });

  test('Offline Twenty-Nine handles bidding, trump, and 3 smart bots', () {
    final engine = OfflineTwentyNineEngine();
    engine.startNewGame(const [
      OfflinePlayerInfo(id: 'p0', name: 'You'),
      OfflinePlayerInfo(id: 'b1', name: 'Bot 1', isBot: true),
      OfflinePlayerInfo(id: 'b2', name: 'Bot 2', isBot: true),
      OfflinePlayerInfo(id: 'b3', name: 'Bot 3', isBot: true),
    ]);
    expect(engine.hands['p0']!.length, 4);
    expect(engine.handleAction('p0', {'type': 'bid', 'value': 16})['ok'], true);
    var guard = 0;
    while (engine.isCurrentTurnBot && guard < 12) {
      engine.performBotStep();
      guard++;
    }
    expect(
      engine.phase == 'bidding' || engine.phase == 'trump_select' || engine.phase == 'playing',
      true,
    );
    if (engine.phase == 'bidding' && !engine.isCurrentTurnBot) {
      expect(engine.handleAction('p0', {'type': 'pass'})['ok'], true);
    }
  });
}
