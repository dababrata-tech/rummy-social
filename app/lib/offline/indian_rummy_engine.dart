import '../models/card_model.dart';
import '../models/game_state.dart';
import '../utils/card_helpers.dart';
import 'offline_cards.dart';

class OfflinePlayerInfo {
  final String id;
  final String name;
  final bool isBot;
  const OfflinePlayerInfo({required this.id, required this.name, this.isBot = false});
}

class OfflineIndianRummyEngine {
  static const int matchBustScore = 250;

  List<OfflinePlayerInfo> players = [];
  Map<String, List<PlayingCardModel>> hands = {};
  List<PlayingCardModel> closedDeck = [];
  List<PlayingCardModel> openDeck = [];
  PlayingCardModel? wildCard;
  int wildRank = 1;
  int currentTurnIndex = 0;
  String phase = 'draw'; // draw | discard | round_over | match_over
  Map<String, bool> dropped = {};
  Map<String, int> turnCounts = {};
  Map<String, int> roundScores = {};
  Map<String, int> totalScores = {};
  Map<String, List<List<String>>> playerGroupIds = {};
  String? winnerId;
  String? matchWinnerId;
  List<String> bustedPlayerIds = [];
  bool isGDeclare = false;

  void startNewGame(List<OfflinePlayerInfo> playerList, {bool resetTotals = true}) {
    players = playerList;
    final deck = OfflineCards.shuffle(OfflineCards.createDecks(count: 2, jokersPerDeck: 1));
    hands = {};
    dropped = {};
    turnCounts = {};
    roundScores = {};
    playerGroupIds = {};
    if (resetTotals) totalScores = {};

    for (final p in players) {
      final dealt = deck.sublist(0, 13);
      deck.removeRange(0, 13);
      hands[p.id] = OfflineCards.sortCards(dealt);
      dropped[p.id] = false;
      turnCounts[p.id] = 0;
      roundScores[p.id] = 0;
      totalScores.putIfAbsent(p.id, () => 0);
    }

    wildCard = deck.removeLast();
    wildRank = wildCard!.isJoker ? 1 : wildCard!.rank;
    openDeck = [deck.removeLast()];
    closedDeck = deck;
    currentTurnIndex = 0;
    phase = 'draw';
    winnerId = null;
    matchWinnerId = null;
    bustedPlayerIds = [];
    isGDeclare = false;
  }

  String get currentTurnPlayerId => players[currentTurnIndex].id;
  bool get isCurrentTurnBot =>
      phase != 'round_over' && phase != 'match_over' && players[currentTurnIndex].isBot;

  void _reshuffleIfNeeded() {
    if (closedDeck.isNotEmpty || openDeck.length <= 1) return;
    final top = openDeck.removeLast();
    closedDeck = OfflineCards.shuffle(openDeck);
    openDeck = [top];
  }

  int _nextActiveIndex(int from) {
    for (var step = 1; step <= players.length; step++) {
      final idx = (from + step) % players.length;
      if (dropped[players[idx].id] != true) return idx;
    }
    return from;
  }

  bool _validateDeclarationGroups(List<List<PlayingCardModel>> groups) {
    var pure = 0;
    var impure = 0;
    var invalid = 0;
    var total = 0;
    for (final g in groups) {
      total += g.length;
      final t = CardHelpers.classifyRummyGroup(g, wildRank);
      if (t == 'pure') {
        pure++;
      } else if (t == 'impure') {
        impure++;
      } else if (t == 'set') {
        // valid set
      } else {
        invalid++;
      }
    }
    return total == 13 && invalid == 0 && pure >= 1 && (pure + impure) >= 2;
  }

  bool _isAllRunsDeclare(List<List<PlayingCardModel>> groups) {
    if (groups.length < 2) return false;
    var hasPure = false;
    for (final g in groups) {
      final t = CardHelpers.classifyRummyGroup(g, wildRank);
      if (t == 'pure') {
        hasPure = true;
      } else if (t != 'impure') {
        return false; // sets or invalid disqualify G
      }
    }
    return hasPure;
  }

  Map<String, List<List<PlayingCardModel>>> lastRevealedGroups = {};
  Map<String, Map<String, dynamic>> lastRevealedGroupMeta = {};

  ({List<List<PlayingCardModel>> groups, int ungroupedIndex}) _resolveSavedGroupsWithMeta(
    List<PlayingCardModel> hand,
    List<List<String>>? savedIds,
  ) {
    if (savedIds == null || savedIds.isEmpty) {
      return (
        groups: hand.isNotEmpty ? [<PlayingCardModel>[...hand]] : <List<PlayingCardModel>>[],
        ungroupedIndex: hand.isNotEmpty ? 0 : -1,
      );
    }
    final byId = {for (final c in hand) c.id: c};
    final used = <String>{};
    final result = <List<PlayingCardModel>>[];
    for (final grpIds in savedIds) {
      final grp = <PlayingCardModel>[];
      for (final id in grpIds) {
        final c = byId[id];
        if (c != null && used.add(id)) grp.add(c);
      }
      if (grp.isNotEmpty) result.add(grp);
    }
    final left = hand.where((c) => !used.contains(c.id)).toList();
    var ungroupedIdx = -1;
    if (left.isNotEmpty) {
      ungroupedIdx = result.length;
      result.add(left);
    }
    return (groups: result, ungroupedIndex: ungroupedIdx);
  }

  ({List<String> types, List<int> points, int totalInvalidPoints, bool hasPure}) _evaluateGroups(
    List<List<PlayingCardModel>> groups, {
    int ungroupedIndex = -1,
  }) {
    final types = <String>[];
    final points = <int>[];
    var totalInvalid = 0;
    for (var i = 0; i < groups.length; i++) {
      final g = groups[i];
      if (i == ungroupedIndex) {
        final pts = g.fold<int>(0, (s, c) => s + OfflineCards.indianRummyPoint(c, wildRank));
        types.add('ungrouped');
        points.add(pts);
        totalInvalid += pts;
      } else {
        final t = CardHelpers.classifyRummyGroup(g, wildRank);
        if (t == 'pure' || t == 'impure' || t == 'set') {
          types.add(t);
          points.add(0);
        } else {
          final pts = g.fold<int>(0, (s, c) => s + OfflineCards.indianRummyPoint(c, wildRank));
          types.add('invalid');
          points.add(pts);
          totalInvalid += pts;
        }
      }
    }
    return (
      types: types,
      points: points,
      totalInvalidPoints: totalInvalid,
      hasPure: types.contains('pure'),
    );
  }

  List<List<PlayingCardModel>> _tryAutoGroupPartial(List<PlayingCardModel> cards) {
    final pool = OfflineCards.sortCards(cards);
    final groups = <List<PlayingCardModel>>[];
    final used = <String>{};
    final bySuit = <String, List<PlayingCardModel>>{};
    for (final c in pool) {
      if (c.isJoker) continue;
      bySuit.putIfAbsent(c.suit, () => []).add(c);
    }
    for (final suitList in bySuit.values) {
      suitList.sort((a, b) => a.rank.compareTo(b.rank));
      var i = 0;
      while (i < suitList.length) {
        final run = [suitList[i]];
        var j = i + 1;
        while (j < suitList.length && suitList[j].rank == run.last.rank + 1) {
          run.add(suitList[j]);
          j++;
        }
        if (run.length >= 3) {
          groups.add(run);
          used.addAll(run.map((c) => c.id));
        }
        i = j;
      }
    }
    final byRank = <int, List<PlayingCardModel>>{};
    for (final c in pool) {
      if (used.contains(c.id) || OfflineCards.isWild(c, wildRank)) continue;
      byRank.putIfAbsent(c.rank, () => []).add(c);
    }
    for (final list in byRank.values) {
      final seen = <String>{};
      final set = <PlayingCardModel>[];
      for (final c in list) {
        if (seen.add(c.suit)) set.add(c);
      }
      if (set.length >= 3) {
        groups.add(set);
        used.addAll(set.map((c) => c.id));
      }
    }
    final left = pool.where((c) => !used.contains(c.id)).toList();
    if (left.isNotEmpty) groups.add(left);
    return groups;
  }

  void _finishRound(String winId, {bool isG = false, List<List<PlayingCardModel>>? winnerGroups}) {
    winnerId = winId;
    isGDeclare = isG;
    final multiplier = isG ? 2 : 1;
    lastRevealedGroups = {};
    lastRevealedGroupMeta = {};

    for (final p in players) {
      final hand = hands[p.id] ?? [];
      if (p.id == winId) {
        roundScores[p.id] = 0;
        final res = winnerGroups != null
            ? (groups: winnerGroups, ungroupedIndex: -1)
            : p.isBot
                ? (groups: _tryAutoGroupPartial(hand), ungroupedIndex: -1)
                : _resolveSavedGroupsWithMeta(hand, playerGroupIds[p.id]);
        final evalRes = _evaluateGroups(res.groups, ungroupedIndex: res.ungroupedIndex);
        lastRevealedGroups[p.id] = res.groups;
        lastRevealedGroupMeta[p.id] = {
          'types': evalRes.types,
          'points': evalRes.points,
          'hasPure': evalRes.hasPure,
        };
      } else if (dropped[p.id] != true) {
        // Human loser: STRICTLY use the exact groups they arranged (even if wrong/invalid or ungrouped)!
        // Without at least 1 valid Pure Sequence => 80 pts; with 1+ Pure => open/invalid cards only (cap 80).
        // Bot loser: bots have no drag UI so score strictly from their exact shown groups.
        final res = p.isBot
            ? (groups: _tryAutoGroupPartial(hand), ungroupedIndex: -1)
            : _resolveSavedGroupsWithMeta(hand, playerGroupIds[p.id]);
        final evalRes = _evaluateGroups(res.groups, ungroupedIndex: res.ungroupedIndex);
        lastRevealedGroups[p.id] = res.groups;
        lastRevealedGroupMeta[p.id] = {
          'types': evalRes.types,
          'points': evalRes.points,
          'hasPure': evalRes.hasPure,
        };
        final basePenalty = evalRes.hasPure
            ? (evalRes.totalInvalidPoints > 80 ? 80 : evalRes.totalInvalidPoints)
            : 80;
        roundScores[p.id] = basePenalty * multiplier;
      } else {
        final res = p.isBot
            ? (groups: _tryAutoGroupPartial(hand), ungroupedIndex: -1)
            : _resolveSavedGroupsWithMeta(hand, playerGroupIds[p.id]);
        final evalRes = _evaluateGroups(res.groups, ungroupedIndex: res.ungroupedIndex);
        lastRevealedGroups[p.id] = res.groups;
        lastRevealedGroupMeta[p.id] = {
          'types': evalRes.types,
          'points': evalRes.points,
          'hasPure': evalRes.hasPure,
        };
      }
      totalScores[p.id] = (totalScores[p.id] ?? 0) + (roundScores[p.id] ?? 0);
    }

    bustedPlayerIds = players
        .where((p) => (totalScores[p.id] ?? 0) >= matchBustScore)
        .map((p) => p.id)
        .toList();
    if (bustedPlayerIds.isNotEmpty) {
      phase = 'match_over';
      final sorted = [...players]
        ..sort((a, b) => (totalScores[a.id] ?? 0).compareTo(totalScores[b.id] ?? 0));
      matchWinnerId = sorted.first.id;
    } else {
      phase = 'round_over';
      matchWinnerId = null;
    }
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

    // Non-turn silent sync for human player's exact arranged groups
    if (type == 'sync_groups') {
      if (dropped[playerId] == true) return {'ok': false, 'error': 'Already dropped'};
      final raw = (action['groups'] as List<dynamic>? ?? []);
      final validIds = (hands[playerId] ?? []).map((c) => c.id).toSet();
      final used = <String>{};
      final sanitized = <List<String>>[];
      for (final g in raw) {
        if (g is! List) continue;
        final clean = <String>[];
        for (final rawId in g) {
          final id = rawId?.toString() ?? '';
          if (id.isNotEmpty && validIds.contains(id) && used.add(id)) clean.add(id);
        }
        if (clean.isNotEmpty) sanitized.add(clean);
      }
      playerGroupIds[playerId] = sanitized;
      return {'ok': true, 'silent': true};
    }

    if (currentTurnPlayerId != playerId) {
      return {'ok': false, 'error': 'Not your turn'};
    }
    final hand = hands[playerId]!;

    if (type == 'drop') {
      final penalty = (turnCounts[playerId] == 0 && phase == 'draw') ? 20 : 40;
      dropped[playerId] = true;
      roundScores[playerId] = penalty;
      final remaining = players.where((p) => dropped[p.id] != true).toList();
      if (remaining.length == 1) {
        _finishRound(remaining.first.id);
      } else {
        currentTurnIndex = _nextActiveIndex(currentTurnIndex);
        phase = 'draw';
      }
      return {'ok': true};
    }

    if (type == 'draw_closed') {
      if (phase != 'draw') return {'ok': false, 'error': 'Discard first'};
      _reshuffleIfNeeded();
      if (closedDeck.isEmpty) return {'ok': false, 'error': 'Deck empty'};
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
      if (phase != 'discard') return {'ok': false, 'error': 'Draw a card first'};
      final cardId = action['cardId']?.toString() ?? '';
      final removed = OfflineCards.removeById(hand, cardId);
      if (removed == null) return {'ok': false, 'error': 'Card not in hand'};
      openDeck.add(removed);
      turnCounts[playerId] = (turnCounts[playerId] ?? 0) + 1;
      phase = 'draw';
      currentTurnIndex = _nextActiveIndex(currentTurnIndex);
      return {'ok': true};
    }

    if (type == 'declare') {
      if (phase != 'discard') return {'ok': false, 'error': 'Draw a card first'};
      final finishId = action['finishCardId']?.toString() ?? '';
      final finish = OfflineCards.removeById(hand, finishId);
      if (finish == null) return {'ok': false, 'error': 'Finish card missing'};

      final rawGroups = (action['groups'] as List<dynamic>? ?? []);
      final byId = {for (final c in hand) c.id: c};
      final resolved = <List<PlayingCardModel>>[];
      final used = <String>{};
      for (final g in rawGroups) {
        final ids = (g as List<dynamic>).cast<String>();
        final cards = <PlayingCardModel>[];
        for (final id in ids) {
          final c = byId[id];
          if (c != null && used.add(id)) cards.add(c);
        }
        if (cards.isNotEmpty) resolved.add(cards);
      }

      var valid = _validateDeclarationGroups(resolved);
      var winningGroups = resolved;
      if (!valid) {
        final auto = _tryAutoGroup13(hand);
        if (auto != null && _validateDeclarationGroups(auto)) {
          valid = true;
          winningGroups = auto;
        }
      }

      if (valid) {
        openDeck.add(finish);
        _finishRound(playerId, isG: _isAllRunsDeclare(winningGroups), winnerGroups: winningGroups);
      } else {
        playerGroupIds[playerId] = resolved.map((g) => g.map((c) => c.id).toList()).toList();
        openDeck.add(finish);
        dropped[playerId] = true;
        roundScores[playerId] = 80;
        final remaining = players.where((p) => dropped[p.id] != true).toList();
        if (remaining.length == 1) {
          _finishRound(remaining.first.id);
        } else {
          currentTurnIndex = _nextActiveIndex(currentTurnIndex);
          phase = 'draw';
        }
      }
      return {'ok': true};
    }

    return {'ok': false, 'error': 'Unknown action'};
  }

  /// Smart bot heuristic:
  /// - Draw: take open card if wild joker or helps form sequence/pair
  /// - Discard: throw away the least-useful highest-point non-joker card
  /// - Declare: auto-declare if 13 cards partition into valid sequences/sets
  void performBotStep() {
    if (!isCurrentTurnBot) return;
    final botId = currentTurnPlayerId;
    final hand = hands[botId]!;

    if (phase == 'draw') {
      final top = openDeck.isNotEmpty ? openDeck.last : null;
      if (top != null && _botWantsCard(hand, top)) {
        handleAction(botId, {'type': 'draw_open'});
      } else {
        handleAction(botId, {'type': 'draw_closed'});
      }
      return;
    }

    if (phase == 'discard') {
      // Check quick valid groups (suit-runs and rank-sets)
      final finishCandidate = _pickWorstDiscard(hand);
      final remaining = hand.where((c) => c.id != finishCandidate.id).toList();
      final autoGroups = _tryAutoGroup13(remaining);
      if (autoGroups != null && _validateDeclarationGroups(autoGroups)) {
        handleAction(botId, {
          'type': 'declare',
          'finishCardId': finishCandidate.id,
          'groups': autoGroups.map((g) => g.map((c) => c.id).toList()).toList(),
        });
        return;
      }
      handleAction(botId, {'type': 'discard', 'cardId': finishCandidate.id});
    }
  }

  bool _botWantsCard(List<PlayingCardModel> hand, PlayingCardModel card) {
    if (OfflineCards.isWild(card, wildRank)) return true;
    final sameSuitClose = hand.any(
      (c) => c.suit == card.suit && (c.rank - card.rank).abs() <= 2 && c.rank != card.rank,
    );
    final sameRank = hand.where((c) => c.rank == card.rank && c.suit != card.suit).length;
    return sameSuitClose || sameRank >= 2;
  }

  PlayingCardModel _pickWorstDiscard(List<PlayingCardModel> hand) {
    PlayingCardModel? worst;
    var worstScore = -9999;

    for (final c in hand) {
      if (OfflineCards.isWild(c, wildRank)) continue;
      final pt = OfflineCards.indianRummyPoint(c, wildRank);
      var utility = 0;
      for (final other in hand) {
        if (other.id == c.id) continue;
        if (other.suit == c.suit && (other.rank - c.rank).abs() == 1) utility += 14;
        if (other.suit == c.suit && (other.rank - c.rank).abs() == 2) utility += 7;
        if (other.rank == c.rank && other.suit != c.suit) utility += 10;
      }
      final discardScore = pt * 2 - utility;
      if (discardScore > worstScore) {
        worstScore = discardScore;
        worst = c;
      }
    }
    return worst ?? hand.last;
  }

  List<List<PlayingCardModel>>? _tryAutoGroup13(List<PlayingCardModel> cards) {
    final pool = OfflineCards.sortCards(cards);
    final groups = <List<PlayingCardModel>>[];
    final bySuit = <String, List<PlayingCardModel>>{};
    for (final c in pool) {
      if (OfflineCards.isWild(c, wildRank)) continue;
      bySuit.putIfAbsent(c.suit, () => []).add(c);
    }
    final used = <String>{};
    for (final suitList in bySuit.values) {
      suitList.sort((a, b) => a.rank.compareTo(b.rank));
      var i = 0;
      while (i < suitList.length) {
        final run = [suitList[i]];
        var j = i + 1;
        while (j < suitList.length && suitList[j].rank == run.last.rank + 1) {
          run.add(suitList[j]);
          j++;
        }
        if (run.length >= 3) {
          groups.add(run);
          used.addAll(run.map((c) => c.id));
        }
        i = j;
      }
    }
    final byRank = <int, List<PlayingCardModel>>{};
    for (final c in pool) {
      if (used.contains(c.id) || OfflineCards.isWild(c, wildRank)) continue;
      byRank.putIfAbsent(c.rank, () => []).add(c);
    }
    for (final rankList in byRank.values) {
      final uniqueSuits = <String>{};
      final set = <PlayingCardModel>[];
      for (final c in rankList) {
        if (uniqueSuits.add(c.suit)) set.add(c);
      }
      if (set.length >= 3) {
        groups.add(set);
        used.addAll(set.map((c) => c.id));
      }
    }
    final left = pool.where((c) => !used.contains(c.id)).toList();
    if (left.isEmpty) return groups;
    return null;
  }

  GameViewState toClientView(String humanId) {
    return GameViewState(
      gameId: 'indian_rummy',
      phase: phase,
      currentTurnPlayerId: currentTurnPlayerId,
      myHand: <PlayingCardModel>[...(hands[humanId] ?? const [])],
      wildCard: wildCard,
      wildRank: wildRank,
      closedDeckCount: closedDeck.length,
      openTopCard: openDeck.isNotEmpty ? openDeck.last : null,
      myDeadwood: null,
      players: players
          .map((p) => GamePlayerSummary(
                id: p.id,
                name: p.name,
                cardCount: (hands[p.id] ?? []).length,
                dropped: dropped[p.id] == true,
                ready: true,
                roundScore: roundScores[p.id] ?? 0,
                totalScore: totalScores[p.id] ?? 0,
              ))
          .toList(),
      winnerId: winnerId,
      raw: {
        'bustScore': matchBustScore,
        'matchWinnerId': matchWinnerId,
        'bustedPlayerIds': bustedPlayerIds,
        'isGDeclare': isGDeclare,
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
        'revealedGroups': (phase == 'round_over' || phase == 'match_over')
            ? {
                for (final entry in lastRevealedGroups.entries)
                  entry.key: entry.value
                      .map((grp) => grp
                          .map((c) => {
                                'id': c.id,
                                'suit': c.suit,
                                'rank': c.rank,
                                'isJoker': c.isJoker,
                              })
                          .toList())
                      .toList(),
              }
            : null,
        'revealedGroupMeta': (phase == 'round_over' || phase == 'match_over')
            ? lastRevealedGroupMeta
            : null,
      },
    );
  }
}
