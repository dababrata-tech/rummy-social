import 'dart:math';
import '../models/card_model.dart';

class OfflineCards {
  static const List<String> suits = ['S', 'H', 'D', 'C'];
  static const Map<String, int> _suitOrder = {'S': 0, 'H': 1, 'D': 2, 'C': 3, 'J': 4};
  static final Random _rng = Random();

  static List<PlayingCardModel> createDecks({int count = 1, int jokersPerDeck = 0}) {
    final deck = <PlayingCardModel>[];
    for (var d = 0; d < count; d++) {
      for (final suit in suits) {
        for (var rank = 1; rank <= 13; rank++) {
          deck.add(PlayingCardModel(
            id: '${suit}_${rank}_$d',
            suit: suit,
            rank: rank,
            isJoker: false,
          ));
        }
      }
      for (var j = 0; j < jokersPerDeck; j++) {
        deck.add(PlayingCardModel(
          id: 'PJ_${j}_$d',
          suit: 'J',
          rank: 0,
          isJoker: true,
        ));
      }
    }
    return deck;
  }

  static List<PlayingCardModel> shuffle(List<PlayingCardModel> cards) {
    final list = [...cards];
    for (var i = list.length - 1; i > 0; i--) {
      final j = _rng.nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
    return list;
  }

  static List<PlayingCardModel> sortCards(List<PlayingCardModel> cards) {
    final list = [...cards];
    list.sort((a, b) {
      final sa = _suitOrder[a.suit] ?? 9;
      final sb = _suitOrder[b.suit] ?? 9;
      if (sa != sb) return sa.compareTo(sb);
      return a.rank.compareTo(b.rank);
    });
    return list;
  }

  static bool isWild(PlayingCardModel c, int? wildRank) {
    return c.isJoker || (wildRank != null && c.rank == wildRank);
  }

  static int indianRummyPoint(PlayingCardModel c, int? wildRank) {
    if (isWild(c, wildRank)) return 0;
    if (c.rank == 1 || c.rank >= 10) return 10;
    return c.rank;
  }

  static int ginRummyPoint(PlayingCardModel c) {
    return c.rank >= 10 ? 10 : c.rank;
  }

  static int hazariPoint(PlayingCardModel c) {
    if (c.rank == 1 || c.rank >= 10) return 10;
    return 5;
  }

  static int hazariRankValue(int rank) => rank == 1 ? 14 : rank;

  static PlayingCardModel? removeById(List<PlayingCardModel> hand, String id) {
    final idx = hand.indexWhere((c) => c.id == id);
    if (idx == -1) return null;
    return hand.removeAt(idx);
  }
}
