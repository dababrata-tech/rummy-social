import 'card_model.dart';
import 'chat_message.dart';
import 'player.dart';

class RoomState {
  final String code;
  final String gameId;
  final String hostId;
  final String status; // waiting | playing
  final int minPlayers;
  final int maxPlayers;
  final List<RoomPlayer> players;
  final List<ChatMessage> chat;

  const RoomState({
    required this.code,
    required this.gameId,
    required this.hostId,
    required this.status,
    required this.minPlayers,
    required this.maxPlayers,
    required this.players,
    required this.chat,
  });

  factory RoomState.fromJson(Map<String, dynamic> json) {
    final rawPlayers = (json['players'] as List<dynamic>? ?? []);
    final rawChat = (json['chat'] as List<dynamic>? ?? []);
    return RoomState(
      code: json['code'] as String,
      gameId: json['gameId'] as String,
      hostId: json['hostId'] as String,
      status: json['status'] as String? ?? 'waiting',
      minPlayers: (json['minPlayers'] as num?)?.toInt() ?? 2,
      maxPlayers: (json['maxPlayers'] as num?)?.toInt() ?? 4,
      players: rawPlayers
          .map((e) => RoomPlayer.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      chat: rawChat
          .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class GamePlayerSummary {
  final String id;
  final String name;
  final int cardCount;
  final bool dropped;
  final bool ready;
  final int roundScore;
  final int totalScore;

  const GamePlayerSummary({
    required this.id,
    required this.name,
    required this.cardCount,
    required this.dropped,
    required this.ready,
    required this.roundScore,
    required this.totalScore,
  });

  factory GamePlayerSummary.fromJson(Map<String, dynamic> json) {
    return GamePlayerSummary(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Player',
      cardCount: (json['cardCount'] as num?)?.toInt() ?? 0,
      dropped: json['dropped'] == true,
      ready: json['ready'] == true,
      roundScore: (json['roundScore'] as num?)?.toInt() ?? 0,
      totalScore: (json['totalScore'] as num?)?.toInt() ?? 0,
    );
  }
}

class GameViewState {
  final String gameId;
  final String phase;
  final String? currentTurnPlayerId;
  final List<PlayingCardModel> myHand;
  final PlayingCardModel? wildCard;
  final int? wildRank;
  final int closedDeckCount;
  final PlayingCardModel? openTopCard;
  final int? myDeadwood;
  final List<GamePlayerSummary> players;
  final String? winnerId;
  final Map<String, dynamic> raw;

  const GameViewState({
    required this.gameId,
    required this.phase,
    required this.currentTurnPlayerId,
    required this.myHand,
    required this.wildCard,
    required this.wildRank,
    required this.closedDeckCount,
    required this.openTopCard,
    required this.myDeadwood,
    required this.players,
    required this.winnerId,
    required this.raw,
  });

  factory GameViewState.fromJson(Map<String, dynamic> json) {
    final hand = (json['myHand'] as List<dynamic>? ?? [])
        .map((e) => PlayingCardModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final players = (json['players'] as List<dynamic>? ?? [])
        .map((e) => GamePlayerSummary.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return GameViewState(
      gameId: json['gameId'] as String,
      phase: json['phase'] as String,
      currentTurnPlayerId: json['currentTurnPlayerId'] as String?,
      myHand: hand,
      wildCard: json['wildCard'] != null
          ? PlayingCardModel.fromJson(Map<String, dynamic>.from(json['wildCard'] as Map))
          : null,
      wildRank: (json['wildRank'] as num?)?.toInt(),
      closedDeckCount: (json['closedDeckCount'] as num?)?.toInt() ?? 0,
      openTopCard: json['openTopCard'] != null
          ? PlayingCardModel.fromJson(Map<String, dynamic>.from(json['openTopCard'] as Map))
          : null,
      myDeadwood: (json['myDeadwood'] as num?)?.toInt(),
      players: players,
      winnerId: json['winnerId'] as String?,
      raw: json,
    );
  }
}
