class PlayingCardModel {
  final String id;
  final String suit; // S, H, D, C, J
  final int rank; // 0 (joker), 1 (A), 2..13
  final bool isJoker;

  const PlayingCardModel({
    required this.id,
    required this.suit,
    required this.rank,
    required this.isJoker,
  });

  factory PlayingCardModel.fromJson(Map<String, dynamic> json) {
    return PlayingCardModel(
      id: json['id'] as String,
      suit: json['suit'] as String,
      rank: (json['rank'] as num).toInt(),
      isJoker: json['isJoker'] == true,
    );
  }

  bool get isRed => suit == 'H' || suit == 'D';

  String get rankLabel {
    if (isJoker) return 'JK';
    switch (rank) {
      case 1:
        return 'A';
      case 11:
        return 'J';
      case 12:
        return 'Q';
      case 13:
        return 'K';
      default:
        return rank.toString();
    }
  }

  String get suitSymbol {
    switch (suit) {
      case 'S':
        return '♠';
      case 'H':
        return '♥';
      case 'D':
        return '♦';
      case 'C':
        return '♣';
      default:
        return '★';
    }
  }
}
