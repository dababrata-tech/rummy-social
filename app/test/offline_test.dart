import 'package:flutter_test/flutter_test.dart';
import 'package:rummy/offline/gin_rummy_engine.dart';
import 'package:rummy/offline/hazari_engine.dart';
import 'package:rummy/offline/indian_rummy_engine.dart';

void main() {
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
}
