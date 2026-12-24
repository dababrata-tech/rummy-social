class UserStats {
  final int gamesPlayed;
  final int gamesWon;
  final int totalPoints;

  const UserStats({
    this.gamesPlayed = 0,
    this.gamesWon = 0,
    this.totalPoints = 0,
  });

  factory UserStats.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const UserStats();
    return UserStats(
      gamesPlayed: (json['gamesPlayed'] as num?)?.toInt() ?? 0,
      gamesWon: (json['gamesWon'] as num?)?.toInt() ?? 0,
      totalPoints: (json['totalPoints'] as num?)?.toInt() ?? 0,
    );
  }

  int get winRate => gamesPlayed == 0 ? 0 : ((gamesWon * 100) / gamesPlayed).round();
}

class UserProfile {
  final String id;
  final String playerTag;
  final String username;
  final String displayName;
  final String avatar;
  final UserStats stats;

  const UserProfile({
    required this.id,
    required this.playerTag,
    required this.username,
    required this.displayName,
    required this.avatar,
    required this.stats,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      playerTag: json['playerTag'] as String? ?? 'RM-000000',
      username: json['username'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'Player',
      avatar: json['avatar'] as String? ?? '😎',
      stats: UserStats.fromJson(
        json['stats'] != null ? Map<String, dynamic>.from(json['stats'] as Map) : null,
      ),
    );
  }
}

class FriendProfile {
  final UserProfile user;
  final String status; // online | in_room | playing | offline
  final String? currentGameId;
  final String? currentRoomCode;

  const FriendProfile({
    required this.user,
    required this.status,
    this.currentGameId,
    this.currentRoomCode,
  });

  bool get isOnline => status != 'offline';

  factory FriendProfile.fromJson(Map<String, dynamic> json) {
    return FriendProfile(
      user: UserProfile.fromJson(json),
      status: json['status'] as String? ?? 'offline',
      currentGameId: json['currentGameId'] as String?,
      currentRoomCode: json['currentRoomCode'] as String?,
    );
  }
}

class FriendRequestItem {
  final String id;
  final UserProfile? from;
  final UserProfile? to;

  const FriendRequestItem({required this.id, this.from, this.to});

  factory FriendRequestItem.fromJson(Map<String, dynamic> json) {
    return FriendRequestItem(
      id: json['id'] as String,
      from: json['from'] != null
          ? UserProfile.fromJson(Map<String, dynamic>.from(json['from'] as Map))
          : null,
      to: json['to'] != null
          ? UserProfile.fromJson(Map<String, dynamic>.from(json['to'] as Map))
          : null,
    );
  }
}

class SearchUserResult {
  final UserProfile user;
  final bool isFriend;
  final bool requestSent;
  final String? incomingRequestId;
  final bool online;

  const SearchUserResult({
    required this.user,
    required this.isFriend,
    required this.requestSent,
    this.incomingRequestId,
    required this.online,
  });

  factory SearchUserResult.fromJson(Map<String, dynamic> json) {
    return SearchUserResult(
      user: UserProfile.fromJson(json),
      isFriend: json['isFriend'] == true,
      requestSent: json['requestSent'] == true,
      incomingRequestId: json['incomingRequestId'] as String?,
      online: json['online'] == true,
    );
  }
}

class GameInvite {
  final UserProfile from;
  final String roomCode;
  final String gameId;

  const GameInvite({
    required this.from,
    required this.roomCode,
    required this.gameId,
  });

  factory GameInvite.fromJson(Map<String, dynamic> json) {
    return GameInvite(
      from: UserProfile.fromJson(Map<String, dynamic>.from(json['from'] as Map)),
      roomCode: json['roomCode'] as String,
      gameId: json['gameId'] as String,
    );
  }
}

class DirectMessageItem {
  final String id;
  final String fromId;
  final String toId;
  final String text;
  final int timestamp;

  const DirectMessageItem({
    required this.id,
    required this.fromId,
    required this.toId,
    required this.text,
    required this.timestamp,
  });

  factory DirectMessageItem.fromJson(Map<String, dynamic> json) {
    return DirectMessageItem(
      id: json['id'] as String,
      fromId: json['fromId'] as String,
      toId: json['toId'] as String,
      text: json['text'] as String? ?? '',
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
    );
  }
}
