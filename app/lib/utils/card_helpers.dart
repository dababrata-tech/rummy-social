import '../models/card_model.dart';

class CardHelpers {
  static bool _isWild(PlayingCardModel c, int? wildRank) {
    return c.isJoker || (wildRank != null && c.rank == wildRank);
  }

  static bool _checkSeqRanks(List<int> ranks, int jokerCount) {
    if (ranks.isEmpty) return true;
    final unique = ranks.toSet();
    if (unique.length != ranks.length) return false;
    final sorted = [...ranks]..sort();
    var gaps = 0;
    for (var i = 1; i < sorted.length; i++) {
      gaps += sorted[i] - sorted[i - 1] - 1;
    }
    return gaps <= jokerCount;
  }

  static String classifyRummyGroup(List<PlayingCardModel> cards, int? wildRank) {
    if (cards.length < 3) return 'invalid';

    // Pure sequence
    if (!cards.any((c) => c.isJoker)) {
      final suit = cards.first.suit;
      if (suit != 'J' && cards.every((c) => c.suit == suit)) {
        final low = cards.map((c) => c.rank).toList();
        if (_checkSeqRanks(low, 0)) return 'pure';
        if (low.contains(1) && _checkSeqRanks(low.map((r) => r == 1 ? 14 : r).toList(), 0)) {
          return 'pure';
        }
      }
    }

    final regulars = cards.where((c) => !_isWild(c, wildRank)).toList();
    final jokers = cards.length - regulars.length;
    if (regulars.isEmpty) return 'invalid';

    // Impure sequence
    final rSuit = regulars.first.suit;
    if (rSuit != 'J' && regulars.every((c) => c.suit == rSuit)) {
      final low = regulars.map((c) => c.rank).toList();
      if (_checkSeqRanks(low, jokers)) return 'impure';
      if (low.contains(1) && _checkSeqRanks(low.map((r) => r == 1 ? 14 : r).toList(), jokers)) {
        return 'impure';
      }
    }

    // Set
    if (cards.length <= 4) {
      final rank = regulars.first.rank;
      final suits = <String>{};
      var ok = true;
      for (final c in regulars) {
        if (c.rank != rank || c.suit == 'J' || suits.contains(c.suit)) {
          ok = false;
          break;
        }
        suits.add(c.suit);
      }
      if (ok) return 'set';
    }

    return 'invalid';
  }

  static int rummyGroupPoints(List<PlayingCardModel> cards, int? wildRank) {
    var total = 0;
    for (final c in cards) {
      if (_isWild(c, wildRank)) continue;
      if (c.rank == 1 || c.rank >= 10) {
        total += 10;
      } else {
        total += c.rank;
      }
    }
    return total;
  }

  static String evaluateHazariCombo(List<PlayingCardModel> cards) {
    if (cards.length < 3) return '';
    final sub = cards.take(3).toList();
    final vals = sub.map((c) => c.rank == 1 ? 14 : c.rank).toList()..sort((a, b) => b.compareTo(a));
    final sameSuit = sub[0].suit == sub[1].suit && sub[1].suit == sub[2].suit;

    if (vals[0] == vals[1] && vals[1] == vals[2]) return 'Troy';
    final isRun = (vals[0] - 1 == vals[1] && vals[1] - 1 == vals[2]) ||
        (vals[0] == 14 && vals[1] == 3 && vals[2] == 2);
    if (isRun && sameSuit) return 'Color Run';
    if (isRun) return 'Run';
    if (sameSuit) return 'Color';
    if (vals[0] == vals[1] || vals[1] == vals[2]) return 'Pair';
    return 'Indi';
  }
}
