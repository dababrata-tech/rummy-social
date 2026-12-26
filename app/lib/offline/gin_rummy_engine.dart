import '../models/card_model.dart';
import '../models/game_state.dart';
import 'indian_rummy_engine.dart';
import 'offline_cards.dart';

class _GinMeld {
  final String type; // set | run
  final List<int> indices;
  final int mask;
  const _GinMeld(this.type, this.indices, this.mask);
}

class OfflineGinRummyEngine {
  static const int targetScore = 100;

  List<OfflinePlayerInfo> players = [];
  Map<String, List<PlayingCardModel>> hands = {};
  List<PlayingCardModel> closedDeck = [];
  List<PlayingCardModel> openDeck = [];
  int currentTurnIndex = 0;
  int firstPassCount = 0;
  String phase = 'first_pass'; // first_pass | draw | discard | round_over | match_over
  Map<String, int> roundScores = {};
  Map<String, int> totalScores = {};
  String? winnerId;

  void startNewGame(List<OfflinePlayerInfo> playerList, {bool resetTotals = true}) {
    players = playerList;
    final deck = OfflineCards.shuffle(OfflineCards.createDecks(count: 1));
    hands = {};
    roundScores = {};
    if (resetTotals) totalScores = {};

    for (final p in players) {
      final dealt = deck.sublist(0, 10);
      deck.removeRange(0, 10);
      hands[p.id] = OfflineCards.sortCards(dealt);
      roundScores[p.id] = 0;
      totalScores.putIfAbsent(p.id, () => 0);
    }

    openDeck = [deck.removeLast()];
    closedDeck = deck;
    currentTurnIndex = 0;
    firstPassCount = 0;
    phase = 'first_pass';
    winnerId = null;
  }

  String get currentTurnPlayerId => players[currentTurnIndex].id;
  bool get isCurrentTurnBot =>
      phase != 'round_over' && phase != 'match_over' && players[currentTurnIndex].isBot;

  int calculateDeadwood(List<PlayingCardModel> cards) {
    final melds = <_GinMeld>[];

    // Sets
    final byRank = <int, List<int>>{};
    for (var i = 0; i < cards.length; i++) {
      byRank.putIfAbsent(cards[i].rank, () => []).add(i);
    }
    for (final idxs in byRank.values) {
      if (idxs.length >= 3) {
        melds.add(_GinMeld('set', idxs, idxs.fold(0, (m, i) => m | (1 << i))));
        if (idxs.length == 4) {
          for (var s = 0; s < 4; s++) {
            final sub = [for (var k = 0; k < 4; k++) if (k != s) idxs[k]];
            melds.add(_GinMeld('set', sub, sub.fold(0, (m, i) => m | (1 << i))));
          }
        }
      }
    }

    // Runs (Ace low)
    final bySuit = <String, List<MapEntry<int, int>>>{};
    for (var i = 0; i < cards.length; i++) {
      bySuit.putIfAbsent(cards[i].suit, () => []).add(MapEntry(i, cards[i].rank));
    }
    for (final list in bySuit.values) {
      list.sort((a, b) => a.value.compareTo(b.value));
      var start = 0;
      while (start < list.length) {
        var end = start;
        while (end + 1 < list.length && list[end + 1].value == list[end].value + 1) {
          end++;
        }
        if (end - start + 1 >= 3) {
          for (var i = start; i <= end - 2; i++) {
            for (var j = i + 2; j <= end; j++) {
              final idxs = list.sublist(i, j + 1).map((e) => e.key).toList();
              melds.add(_GinMeld('run', idxs, idxs.fold(0, (m, k) => m | (1 << k))));
            }
          }
        }
        start = end + 1;
      }
    }

    var best = cards.fold<int>(0, (s, c) => s + OfflineCards.ginRummyPoint(c));
    var bestMask = 0;
    var bestMelds = <_GinMeld>[];
    void dfs(int idx, int usedMask, List<_GinMeld> picked) {
      var dw = 0;
      for (var i = 0; i < cards.length; i++) {
        if ((usedMask & (1 << i)) == 0) dw += OfflineCards.ginRummyPoint(cards[i]);
      }
      if (dw < best) {
        best = dw;
        bestMask = usedMask;
        bestMelds = [...picked];
      }
      if (best == 0) return;
      for (var i = idx; i < melds.length; i++) {
        if ((usedMask & melds[i].mask) != 0) continue;
        picked.add(melds[i]);
        dfs(i + 1, usedMask | melds[i].mask, picked);
        picked.removeLast();
        if (best == 0) return;
      }
    }

    dfs(0, 0, []);
    return best;
  }

  List<PlayingCardModel> _applyLayoffs(
    List<PlayingCardModel> knockerCards,
    List<PlayingCardModel> oppCards,
  ) {
    // Recompute knocker melds & opponent unmelded
    List<PlayingCardModel> unmeldedOf(List<PlayingCardModel> cards) {
      final melds = <_GinMeld>[];
      final byRank = <int, List<int>>{};
      for (var i = 0; i < cards.length; i++) {
        byRank.putIfAbsent(cards[i].rank, () => []).add(i);
      }
      for (final idxs in byRank.values) {
        if (idxs.length >= 3) {
          melds.add(_GinMeld('set', idxs, idxs.fold(0, (m, i) => m | (1 << i))));
        }
      }
      final bySuit = <String, List<MapEntry<int, int>>>{};
      for (var i = 0; i < cards.length; i++) {
        bySuit.putIfAbsent(cards[i].suit, () => []).add(MapEntry(i, cards[i].rank));
      }
      for (final list in bySuit.values) {
        list.sort((a, b) => a.value.compareTo(b.value));
        var start = 0;
        while (start < list.length) {
          var end = start;
          while (end + 1 < list.length && list[end + 1].value == list[end].value + 1) end++;
          if (end - start + 1 >= 3) {
            final idxs = list.sublist(start, end + 1).map((e) => e.key).toList();
            melds.add(_GinMeld('run', idxs, idxs.fold(0, (m, k) => m | (1 << k))));
          }
          start = end + 1;
        }
      }
      var best = cards.fold<int>(0, (s, c) => s + OfflineCards.ginRummyPoint(c));
      var bestMask = 0;
      void dfs(int i, int mask) {
        var dw = 0;
        for (var k = 0; k < cards.length; k++) {
          if ((mask & (1 << k)) == 0) dw += OfflineCards.ginRummyPoint(cards[k]);
        }
        if (dw < best) {
          best = dw;
          bestMask = mask;
        }
        for (var j = i; j < melds.length; j++) {
          if ((mask & melds[j].mask) == 0) dfs(j + 1, mask | melds[j].mask);
        }
      }
      dfs(0, 0);
      return [for (var i = 0; i < cards.length; i++) if ((bestMask & (1 << i)) == 0) cards[i]];
    }

    final oppUnmelded = unmeldedOf(oppCards);
    final knockerMelds = <Map<String, dynamic>>[];
    final byRank = <int, List<PlayingCardModel>>{};
    for (final c in knockerCards) {
      byRank.putIfAbsent(c.rank, () => []).add(c);
    }
    for (final g in byRank.values) {
      if (g.length >= 3) knockerMelds.add({'type': 'set', 'cards': [...g]});
    }
    final bySuit = <String, List<PlayingCardModel>>{};
    for (final c in knockerCards) {
      bySuit.putIfAbsent(c.suit, () => []).add(c);
    }
    for (final g in bySuit.values) {
      g.sort((a, b) => a.rank.compareTo(b.rank));
      var start = 0;
      while (start < g.length) {
        var end = start;
        while (end + 1 < g.length && g[end + 1].rank == g[end].rank + 1) end++;
        if (end - start + 1 >= 3) {
          knockerMelds.add({'type': 'run', 'cards': g.sublist(start, end + 1)});
        }
        start = end + 1;
      }
    }

    var changed = true;
    while (changed) {
      changed = false;
      for (var i = oppUnmelded.length - 1; i >= 0; i--) {
        final card = oppUnmelded[i];
        for (final m in knockerMelds) {
          final mCards = m['cards'] as List<PlayingCardModel>;
          if (m['type'] == 'set' && mCards.length < 4 && card.rank == mCards.first.rank) {
            mCards.add(card);
            oppUnmelded.removeAt(i);
            changed = true;
            break;
          }
          if (m['type'] == 'run' && card.suit == mCards.first.suit) {
            final ranks = mCards.map((c) => c.rank).toList()..sort();
            if (card.rank == ranks.first - 1 || card.rank == ranks.last + 1) {
              mCards.add(card);
              oppUnmelded.removeAt(i);
              changed = true;
              break;
            }
          }
        }
      }
    }
    return oppUnmelded;
  }

  void _resolveShowdown(String knockerId, bool isGin) {
    final opp = players.firstWhere((p) => p.id != knockerId);
    final knockerDw = calculateDeadwood(hands[knockerId]!);
    final oppDw = isGin
        ? calculateDeadwood(hands[opp.id]!)
        : _applyLayoffs(hands[knockerId]!, hands[opp.id]!)
            .fold<int>(0, (s, c) => s + OfflineCards.ginRummyPoint(c));

    int points;
    if (isGin) {
      winnerId = knockerId;
      points = 25 + oppDw;
    } else if (knockerDw < oppDw) {
      winnerId = knockerId;
      points = oppDw - knockerDw;
    } else {
      winnerId = opp.id;
      points = knockerDw - oppDw + 25;
    }
    roundScores[winnerId!] = points;
    totalScores[winnerId!] = (totalScores[winnerId!] ?? 0) + points;
    phase = (totalScores[winnerId!] ?? 0) >= targetScore ? 'match_over' : 'round_over';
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
    if (currentTurnPlayerId != playerId) return {'ok': false, 'error': 'Not your turn'};

    final hand = hands[playerId]!;

    if (phase == 'first_pass') {
      if (type == 'pass') {
        firstPassCount++;
        if (firstPassCount >= 2) {
          phase = 'draw';
          currentTurnIndex = 0;
        } else {
          currentTurnIndex = (currentTurnIndex + 1) % 2;
        }
        return {'ok': true};
      }
      if (type == 'draw_open') {
        hand.add(openDeck.removeLast());
        phase = 'discard';
        return {'ok': true};
      }
      return {'ok': false, 'error': 'Take open card or pass'};
    }

    if (type == 'draw_closed') {
      if (phase != 'draw') return {'ok': false, 'error': 'Discard first'};
      if (closedDeck.length <= 2) {
        phase = 'round_over';
        winnerId = null;
        return {'ok': true};
      }
      hand.add(closedDeck.removeLast());
      phase = 'discard';
      return {'ok': true};
    }

    if (type == 'draw_open') {
      if (phase != 'draw') return {'ok': false, 'error': 'Discard first'};
      if (openDeck.isEmpty) return {'ok': false, 'error': 'Open pile empty'};
      hand.add(openDeck.removeLast());
      phase = 'discard';
      return {'ok': true};
    }

    if (type == 'discard') {
      if (phase != 'discard') return {'ok': false, 'error': 'Draw first'};
      final card = OfflineCards.removeById(hand, action['cardId']?.toString() ?? '');
      if (card == null) return {'ok': false, 'error': 'Card not found'};
      openDeck.add(card);
      phase = 'draw';
      currentTurnIndex = (currentTurnIndex + 1) % 2;
      return {'ok': true};
    }

    if (type == 'knock' || type == 'gin') {
      if (phase != 'discard') return {'ok': false, 'error': 'Draw first'};
      final card = OfflineCards.removeById(hand, action['cardId']?.toString() ?? '');
      if (card == null) return {'ok': false, 'error': 'Card not found'};
      final dw = calculateDeadwood(hand);
      if (type == 'gin' && dw != 0) {
        hand.add(card);
        return {'ok': false, 'error': 'Cannot Gin with deadwood $dw'};
      }
      if (type == 'knock' && dw > 10) {
        hand.add(card);
        return {'ok': false, 'error': 'Deadwood must be <= 10 to knock (now $dw)'};
      }
      openDeck.add(card);
      _resolveShowdown(playerId, dw == 0);
      return {'ok': true};
    }

    return {'ok': false, 'error': 'Unknown action'};
  }

  void performBotStep() {
    if (!isCurrentTurnBot) return;
    final botId = currentTurnPlayerId;
    final hand = hands[botId]!;

    if (phase == 'first_pass') {
      final top = openDeck.isNotEmpty ? openDeck.last : null;
      if (top != null && _improvesDeadwood(hand, top)) {
        handleAction(botId, {'type': 'draw_open'});
      } else {
        handleAction(botId, {'type': 'pass'});
      }
      return;
    }

    if (phase == 'draw') {
      final top = openDeck.isNotEmpty ? openDeck.last : null;
      if (top != null && _improvesDeadwood(hand, top)) {
        handleAction(botId, {'type': 'draw_open'});
      } else {
        handleAction(botId, {'type': 'draw_closed'});
      }
      return;
    }

    if (phase == 'discard') {
      PlayingCardModel bestDiscard = hand.first;
      var bestDw = 9999;
      for (final c in hand) {
        final sub = hand.where((x) => x.id != c.id).toList();
        final dw = calculateDeadwood(sub);
        if (dw < bestDw) {
          bestDw = dw;
          bestDiscard = c;
        }
      }
      if (bestDw == 0) {
        handleAction(botId, {'type': 'gin', 'cardId': bestDiscard.id});
      } else if (bestDw <= 10) {
        handleAction(botId, {'type': 'knock', 'cardId': bestDiscard.id});
      } else {
        handleAction(botId, {'type': 'discard', 'cardId': bestDiscard.id});
      }
    }
  }

  bool _improvesDeadwood(List<PlayingCardModel> hand, PlayingCardModel candidate) {
    final base = calculateDeadwood(hand);
    final withCard = [...hand, candidate];
    for (final c in hand) {
      final sub = withCard.where((x) => x.id != c.id).toList();
      if (calculateDeadwood(sub) < base) return true;
    }
    return false;
  }

  GameViewState toClientView(String humanId) {
    final myHand = <PlayingCardModel>[...(hands[humanId] ?? const [])];
    return GameViewState(
      gameId: 'gin_rummy',
      phase: phase,
      currentTurnPlayerId: currentTurnPlayerId,
      myHand: myHand,
      wildCard: null,
      wildRank: null,
      closedDeckCount: closedDeck.length,
      openTopCard: openDeck.isNotEmpty ? openDeck.last : null,
      myDeadwood: myHand.length == 10 ? calculateDeadwood(myHand) : null,
      players: players
          .map((p) => GamePlayerSummary(
                id: p.id,
                name: p.name,
                cardCount: (hands[p.id] ?? []).length,
                dropped: false,
                ready: true,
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
