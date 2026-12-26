import '../models/card_model.dart';
import '../models/game_state.dart';
import 'indian_rummy_engine.dart';
import 'offline_cards.dart';

class _HazariEval {
  final int category; // 6=Troy, 5=ColorRun, 4=Run, 3=Color, 2=Pair, 1=Indi
  final List<double> tiebreak;
  const _HazariEval(this.category, this.tiebreak);
}

class OfflineHazariEngine {
  static const int targetScore = 1000;

  List<OfflinePlayerInfo> players = [];
  Map<String, List<PlayingCardModel>> hands = {};
  Map<String, List<List<PlayingCardModel>>?> arranged = {};
  String phase = 'arrange'; // arrange | round_over | match_over
  Map<String, int> roundScores = {};
  Map<String, int> totalScores = {};
  String? winnerId;

  void startNewGame(List<OfflinePlayerInfo> playerList, {bool resetTotals = true}) {
    players = playerList;
    final deck = OfflineCards.shuffle(OfflineCards.createDecks(count: 1));
    hands = {};
    arranged = {};
    roundScores = {};
    if (resetTotals) totalScores = {};

    for (final p in players) {
      final dealt = deck.sublist(0, 13);
      deck.removeRange(0, 13);
      hands[p.id] = OfflineCards.sortCards(dealt);
      arranged[p.id] = null;
      roundScores[p.id] = 0;
      totalScores.putIfAbsent(p.id, () => 0);
    }

    phase = 'arrange';
    winnerId = null;

    // Bots immediately prepare their best 3-3-3-4 arrangement
    for (final p in players) {
      if (p.isBot) {
        arranged[p.id] = autoArrange(hands[p.id]!);
      }
    }
  }

  _HazariEval _evalThree(List<PlayingCardModel> cards) {
    final vals = cards.map((c) => OfflineCards.hazariRankValue(c.rank)).toList()
      ..sort((a, b) => b.compareTo(a));
    final sameSuit = cards[0].suit == cards[1].suit && cards[1].suit == cards[2].suit;

    if (vals[0] == vals[1] && vals[1] == vals[2]) {
      return _HazariEval(6, [vals[0].toDouble()]);
    }
    var isRun = false;
    var runHigh = vals[0].toDouble();
    if (vals[0] - 1 == vals[1] && vals[1] - 1 == vals[2]) {
      isRun = true;
    } else if (vals[0] == 14 && vals[1] == 3 && vals[2] == 2) {
      isRun = true;
      runHigh = 13.5;
    }
    if (isRun && sameSuit) return _HazariEval(5, [runHigh]);
    if (isRun) return _HazariEval(4, [runHigh]);
    if (sameSuit) return _HazariEval(3, vals.map((e) => e.toDouble()).toList());
    if (vals[0] == vals[1]) return _HazariEval(2, [vals[0].toDouble(), vals[2].toDouble()]);
    if (vals[1] == vals[2]) return _HazariEval(2, [vals[1].toDouble(), vals[0].toDouble()]);
    return _HazariEval(1, vals.map((e) => e.toDouble()).toList());
  }

  int _compare(_HazariEval a, _HazariEval b) {
    if (a.category != b.category) return a.category - b.category;
    final len = a.tiebreak.length > b.tiebreak.length ? a.tiebreak.length : b.tiebreak.length;
    for (var i = 0; i < len; i++) {
      final da = i < a.tiebreak.length ? a.tiebreak[i] : 0;
      final db = i < b.tiebreak.length ? b.tiebreak[i] : 0;
      if (da != db) return da > db ? 1 : -1;
    }
    return 0;
  }

  _HazariEval _evalGroup(List<PlayingCardModel> cards) {
    if (cards.length == 3) return _evalThree(cards);
    _HazariEval? best;
    for (var skip = 0; skip < cards.length; skip++) {
      final sub = [for (var i = 0; i < cards.length; i++) if (i != skip) cards[i]];
      final ev = _evalThree(sub);
      if (best == null || _compare(ev, best) > 0) best = ev;
    }
    return best!;
  }

  List<List<PlayingCardModel>> autoArrange(List<PlayingCardModel> hand) {
    final pool = [...hand];
    final groups = <List<PlayingCardModel>>[];
    for (var g = 0; g < 3; g++) {
      List<int>? bestIdx;
      _HazariEval? bestEv;
      for (var i = 0; i < pool.length - 2; i++) {
        for (var j = i + 1; j < pool.length - 1; j++) {
          for (var k = j + 1; k < pool.length; k++) {
            final ev = _evalThree([pool[i], pool[j], pool[k]]);
            if (bestEv == null || _compare(ev, bestEv) > 0) {
              bestEv = ev;
              bestIdx = [i, j, k];
            }
          }
        }
      }
      groups.add(bestIdx!.map((idx) => pool[idx]).toList());
      for (var m = bestIdx.length - 1; m >= 0; m--) {
        pool.removeAt(bestIdx[m]);
      }
    }
    groups.add(pool);
    return groups;
  }

  void _resolveRound() {
    for (var g = 0; g < 4; g++) {
      var pot = 0;
      String? groupWinId;
      _HazariEval? bestEv;
      for (final p in players) {
        final cards = arranged[p.id]![g];
        pot += cards.fold(0, (s, c) => s + OfflineCards.hazariPoint(c));
        final ev = _evalGroup(cards);
        if (bestEv == null || _compare(ev, bestEv) > 0) {
          bestEv = ev;
          groupWinId = p.id;
        }
      }
      roundScores[groupWinId!] = (roundScores[groupWinId] ?? 0) + pot;
    }

    var top = -1;
    for (final p in players) {
      totalScores[p.id] = (totalScores[p.id] ?? 0) + (roundScores[p.id] ?? 0);
      if ((totalScores[p.id] ?? 0) > top) {
        top = totalScores[p.id]!;
        winnerId = p.id;
      }
    }
    phase = top >= targetScore ? 'match_over' : 'round_over';
  }

  Map<String, dynamic> handleAction(String playerId, Map<String, dynamic> action) {
    final type = action['type']?.toString() ?? '';
    if (phase == 'round_over' || phase == 'match_over') {
      if (type == 'next_round') {
        startNewGame(players, resetTotals: phase == 'match_over');
        return {'ok': true};
      }
      return {'ok': false, 'error': 'Round is over'};
    }

    if (type == 'auto_arrange') {
      arranged[playerId] = autoArrange(hands[playerId]!);
      if (players.every((p) => arranged[p.id] != null)) _resolveRound();
      return {'ok': true};
    }

    if (type == 'submit_arrangement') {
      final raw = action['groups'] as List<dynamic>?;
      if (raw == null || raw.length != 4) {
        return {'ok': false, 'error': 'Provide 4 groups (3, 3, 3, 4)'};
      }
      final byId = {for (final c in hands[playerId]!) c.id: c};
      const expected = [3, 3, 3, 4];
      final resolved = <List<PlayingCardModel>>[];
      final used = <String>{};
      for (var i = 0; i < 4; i++) {
        final ids = (raw[i] as List<dynamic>).cast<String>();
        if (ids.length != expected[i]) {
          return {'ok': false, 'error': 'Group sizes must be 3, 3, 3, 4'};
        }
        final grp = <PlayingCardModel>[];
        for (final id in ids) {
          final c = byId[id];
          if (c == null || !used.add(id)) {
            return {'ok': false, 'error': 'Invalid card selection'};
          }
          grp.add(c);
        }
        resolved.add(grp);
      }
      final e1 = _evalThree(resolved[0]);
      final e2 = _evalThree(resolved[1]);
      final e3 = _evalThree(resolved[2]);
      if (_compare(e1, e2) < 0 || _compare(e2, e3) < 0) {
        return {'ok': false, 'error': 'Order groups strongest to weakest (G1 ≥ G2 ≥ G3)'};
      }
      arranged[playerId] = resolved;
      if (players.every((p) => arranged[p.id] != null)) _resolveRound();
      return {'ok': true};
    }

    return {'ok': false, 'error': 'Unknown action'};
  }

  GameViewState toClientView(String humanId) {
    return GameViewState(
      gameId: 'hazari',
      phase: phase,
      currentTurnPlayerId: humanId,
      myHand: <PlayingCardModel>[...(hands[humanId] ?? const [])],
      wildCard: null,
      wildRank: null,
      closedDeckCount: 0,
      openTopCard: null,
      myDeadwood: null,
      players: players
          .map((p) => GamePlayerSummary(
                id: p.id,
                name: p.name,
                cardCount: (hands[p.id] ?? []).length,
                dropped: false,
                ready: arranged[p.id] != null,
                roundScore: roundScores[p.id] ?? 0,
                totalScore: totalScores[p.id] ?? 0,
              ))
          .toList(),
      winnerId: winnerId,
      raw: {
        'revealedHands': (phase == 'round_over' || phase == 'match_over')
            ? {
                for (final p in players)
                  p.id: (hands[p.id] ?? [])
                      .map((c) => {
                            'id': c.id,
                            'suit': c.suit,
                            'rank': c.rank,
                            'isJoker': c.isJoker,
                          })
                      .toList(),
              }
            : null,
      },
    );
  }
}
