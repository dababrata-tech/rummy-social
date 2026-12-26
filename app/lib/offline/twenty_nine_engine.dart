import '../models/card_model.dart';
import '../models/game_state.dart';
import 'indian_rummy_engine.dart';
import 'offline_cards.dart';

class OfflineTwentyNineEngine {
  static const Set<int> _validRanks = {1, 7, 8, 9, 10, 11, 12, 13};
  static const Map<int, int> _strength = {11: 8, 9: 7, 1: 6, 10: 5, 13: 4, 12: 3, 8: 2, 7: 1};
  static const Map<int, int> _points = {11: 3, 9: 2, 1: 1, 10: 1, 13: 0, 12: 0, 8: 0, 7: 0};

  static int cardPoints(PlayingCardModel c) => _points[c.rank] ?? 0;
  static int cardStrength(PlayingCardModel c) => _strength[c.rank] ?? 0;

  List<OfflinePlayerInfo> players = [];
  Map<String, List<PlayingCardModel>> hands = {};
  Map<String, List<PlayingCardModel>> reserve = {};
  String phase = 'bidding'; // bidding | trump_select | playing | round_over
  int currentTurnIndex = 0;
  String? bidderId;
  int highestBid = 0;
  Set<String> passed = {};
  String? trumpSuit;
  bool trumpRevealed = false;
  List<Map<String, dynamic>> trick = []; // { playerId, card }
  int tricksPlayed = 0;
  List<int> teamPoints = [0, 0];
  Map<String, int> roundScores = {};
  Map<String, int> totalScores = {};
  String? winnerId;
  int? winningTeam;

  int _teamOfSeat(int seat) => seat % 2 == 0 ? 0 : 1;
  int _seatOf(String id) => players.indexWhere((p) => p.id == id);

  List<PlayingCardModel> _sort(List<PlayingCardModel> list) {
    const order = {'S': 0, 'H': 1, 'D': 2, 'C': 3};
    final out = [...list];
    out.sort((a, b) {
      final sa = order[a.suit] ?? 9;
      final sb = order[b.suit] ?? 9;
      if (sa != sb) return sa.compareTo(sb);
      return cardStrength(b).compareTo(cardStrength(a));
    });
    return out;
  }

  void startNewGame(List<OfflinePlayerInfo> playerList, {bool resetTotals = true}) {
    players = playerList;
    final deck = OfflineCards.shuffle(
      OfflineCards.createDecks(count: 1).where((c) => _validRanks.contains(c.rank)).toList(),
    );
    hands = {};
    reserve = {};
    roundScores = {};
    if (resetTotals) totalScores = {};

    for (final p in players) {
      final first4 = deck.sublist(0, 4);
      deck.removeRange(0, 4);
      final next4 = deck.sublist(0, 4);
      deck.removeRange(0, 4);
      hands[p.id] = _sort(first4);
      reserve[p.id] = next4;
      roundScores[p.id] = 0;
      totalScores.putIfAbsent(p.id, () => 0);
    }

    phase = 'bidding';
    currentTurnIndex = 0;
    bidderId = null;
    highestBid = 0;
    passed = {};
    trumpSuit = null;
    trumpRevealed = false;
    trick = [];
    tricksPlayed = 0;
    teamPoints = [0, 0];
    winnerId = null;
    winningTeam = null;
  }

  String get currentTurnPlayerId => players[currentTurnIndex].id;
  bool get isCurrentTurnBot => phase != 'round_over' && players[currentTurnIndex].isBot;

  void _dealRemaining() {
    for (final p in players) {
      hands[p.id] = _sort([...(hands[p.id] ?? []), ...(reserve[p.id] ?? [])]);
      reserve[p.id] = [];
    }
  }

  int _nextBidder(int from) {
    for (var s = 1; s <= 4; s++) {
      final idx = (from + s) % 4;
      if (!passed.contains(players[idx].id)) return idx;
    }
    return from;
  }

  Map<String, dynamic> _resolveTrickWinner() {
    final leadSuit = (trick.first['card'] as PlayingCardModel).suit;
    var best = trick.first;
    for (var i = 1; i < trick.length; i++) {
      final cur = trick[i];
      final bc = best['card'] as PlayingCardModel;
      final cc = cur['card'] as PlayingCardModel;
      final bestTrump = trumpRevealed && bc.suit == trumpSuit;
      final curTrump = trumpRevealed && cc.suit == trumpSuit;
      if (curTrump && !bestTrump) {
        best = cur;
      } else if (curTrump && bestTrump) {
        if (cardStrength(cc) > cardStrength(bc)) best = cur;
      } else if (!bestTrump && cc.suit == leadSuit && bc.suit == leadSuit) {
        if (cardStrength(cc) > cardStrength(bc)) best = cur;
      }
    }
    return best;
  }

  Map<String, dynamic> handleAction(String playerId, Map<String, dynamic> action) {
    final type = action['type']?.toString() ?? '';
    if (phase == 'round_over') {
      if (type == 'next_round') {
        startNewGame(players, resetTotals: false);
        return {'ok': true};
      }
      return {'ok': false, 'error': 'Round is over'};
    }
    if (currentTurnPlayerId != playerId) return {'ok': false, 'error': 'Not your turn'};

    if (phase == 'bidding') {
      if (type == 'pass') {
        passed.add(playerId);
        final rem = players.where((p) => !passed.contains(p.id)).toList();
        if (highestBid == 0 && rem.isEmpty) {
          bidderId = players.first.id;
          highestBid = 16;
          phase = 'trump_select';
          currentTurnIndex = 0;
        } else if (highestBid > 0 && rem.length <= 1) {
          phase = 'trump_select';
          currentTurnIndex = _seatOf(bidderId!);
        } else {
          currentTurnIndex = _nextBidder(currentTurnIndex);
        }
        return {'ok': true};
      }
      if (type == 'bid') {
        final v = (action['value'] as num?)?.toInt() ?? 0;
        final minBid = highestBid == 0 ? 16 : highestBid + 1;
        if (v < minBid || v > 28) return {'ok': false, 'error': 'Bid must be $minBid–28'};
        highestBid = v;
        bidderId = playerId;
        final rem = players.where((p) => !passed.contains(p.id)).toList();
        if (v == 28 || rem.length <= 1) {
          phase = 'trump_select';
          currentTurnIndex = _seatOf(bidderId!);
        } else {
          currentTurnIndex = _nextBidder(currentTurnIndex);
        }
        return {'ok': true};
      }
      return {'ok': false, 'error': 'Bid (16–28) or Pass'};
    }

    if (phase == 'trump_select') {
      if (type == 'select_trump') {
        final s = (action['suit']?.toString() ?? '').toUpperCase();
        if (!['S', 'H', 'D', 'C'].contains(s)) return {'ok': false, 'error': 'Invalid suit'};
        trumpSuit = s;
        trumpRevealed = false;
        _dealRemaining();
        phase = 'playing';
        currentTurnIndex = 0;
        return {'ok': true};
      }
      return {'ok': false, 'error': 'Pick trump suit first'};
    }

    if (phase == 'playing') {
      final hand = hands[playerId]!;
      if (type == 'reveal_trump') {
        if (trick.isEmpty) return {'ok': false, 'error': 'Cannot reveal on lead'};
        final leadSuit = (trick.first['card'] as PlayingCardModel).suit;
        if (hand.any((c) => c.suit == leadSuit)) {
          return {'ok': false, 'error': 'You still have lead suit'};
        }
        trumpRevealed = true;
        return {'ok': true};
      }
      if (type == 'play_card') {
        final cardId = action['cardId']?.toString() ?? '';
        final idx = hand.indexWhere((c) => c.id == cardId);
        if (idx == -1) return {'ok': false, 'error': 'Card not in hand'};
        final card = hand[idx];
        if (trick.isNotEmpty) {
          final leadSuit = (trick.first['card'] as PlayingCardModel).suit;
          if (hand.any((c) => c.suit == leadSuit) && card.suit != leadSuit) {
            return {'ok': false, 'error': 'Must follow lead suit'};
          }
        }
        hand.removeAt(idx);
        trick.add({'playerId': playerId, 'card': card});

        if (trick.length < 4) {
          currentTurnIndex = (currentTurnIndex + 1) % 4;
          return {'ok': true};
        }

        final winEntry = _resolveTrickWinner();
        final winSeat = _seatOf(winEntry['playerId'] as String);
        final winTeam = _teamOfSeat(winSeat);
        var pts = trick.fold<int>(0, (s, e) => s + cardPoints(e['card'] as PlayingCardModel));
        tricksPlayed++;
        if (tricksPlayed == 8) pts += 1; // last trick bonus -> 29 total!
        teamPoints[winTeam] += pts;
        trick = [];

        if (tricksPlayed >= 8) {
          final bidTeam = _teamOfSeat(_seatOf(bidderId!));
          final winTeamFinal = teamPoints[bidTeam] >= highestBid ? bidTeam : (1 - bidTeam);
          winningTeam = winTeamFinal;
          winnerId = players.firstWhere((p) => _teamOfSeat(_seatOf(p.id)) == winTeamFinal).id;
          phase = 'round_over';
          for (var i = 0; i < players.length; i++) {
            final t = _teamOfSeat(i);
            final p = players[i];
            roundScores[p.id] = t == winTeamFinal ? teamPoints[t] : 0;
            totalScores[p.id] = (totalScores[p.id] ?? 0) + (t == winTeamFinal ? 1 : 0);
          }
        } else {
          currentTurnIndex = winSeat;
        }
        return {'ok': true};
      }
    }

    return {'ok': false, 'error': 'Unknown action'};
  }

  void performBotStep() {
    if (!isCurrentTurnBot) return;
    final id = currentTurnPlayerId;
    final hand = hands[id]!;

    if (phase == 'bidding') {
      final pts = hand.fold<int>(0, (s, c) => s + cardPoints(c));
      if (highestBid == 0 && pts >= 3) {
        handleAction(id, {'type': 'bid', 'value': 16});
      } else if (highestBid < 18 && pts >= 5) {
        handleAction(id, {'type': 'bid', 'value': highestBid + 1});
      } else {
        handleAction(id, {'type': 'pass'});
      }
      return;
    }

    if (phase == 'trump_select') {
      final counts = <String, int>{};
      for (final c in hand) {
        counts[c.suit] = (counts[c.suit] ?? 0) + 1 + cardPoints(c);
      }
      final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      handleAction(id, {'type': 'select_trump', 'suit': best});
      return;
    }

    if (phase == 'playing') {
      if (trick.isNotEmpty) {
        final leadSuit = (trick.first['card'] as PlayingCardModel).suit;
        final follow = hand.where((c) => c.suit == leadSuit).toList();
        if (follow.isNotEmpty) {
          follow.sort((a, b) => cardStrength(b).compareTo(cardStrength(a)));
          handleAction(id, {'type': 'play_card', 'cardId': follow.first.id});
          return;
        }
        if (!trumpRevealed && hand.any((c) => c.suit == trumpSuit)) {
          handleAction(id, {'type': 'reveal_trump'});
          return;
        }
        final trumps = trumpRevealed ? hand.where((c) => c.suit == trumpSuit).toList() : <PlayingCardModel>[];
        if (trumps.isNotEmpty) {
          handleAction(id, {'type': 'play_card', 'cardId': trumps.first.id});
          return;
        }
      }
      // Lead/discard strongest low-risk card
      final sorted = [...hand]..sort((a, b) => cardStrength(a).compareTo(cardStrength(b)));
      handleAction(id, {'type': 'play_card', 'cardId': sorted.last.id});
    }
  }

  GameViewState toClientView(String humanId) {
    final isBidder = bidderId == humanId;
    return GameViewState(
      gameId: 'twenty_nine',
      phase: phase,
      currentTurnPlayerId: currentTurnPlayerId,
      myHand: <PlayingCardModel>[...(hands[humanId] ?? const [])],
      wildCard: null,
      wildRank: null,
      closedDeckCount: 0,
      openTopCard: null,
      myDeadwood: null,
      players: [
        for (var i = 0; i < players.length; i++)
          GamePlayerSummary(
            id: players[i].id,
            name: players[i].name,
            cardCount: (hands[players[i].id] ?? []).length,
            dropped: false,
            ready: true,
            roundScore: roundScores[players[i].id] ?? 0,
            totalScore: totalScores[players[i].id] ?? 0,
          ),
      ],
      winnerId: winnerId,
      raw: {
        'highestBid': highestBid,
        'bidderId': bidderId,
        'trumpSuit': trumpRevealed || isBidder ? trumpSuit : null,
        'trumpRevealed': trumpRevealed,
        'trick': trick
            .map((e) => {
                  'playerId': e['playerId'],
                  'card': {
                    'id': (e['card'] as PlayingCardModel).id,
                    'suit': (e['card'] as PlayingCardModel).suit,
                    'rank': (e['card'] as PlayingCardModel).rank,
                    'isJoker': false,
                  },
                })
            .toList(),
        'tricksPlayed': tricksPlayed,
        'teamPoints': teamPoints,
      },
    );
  }
}
