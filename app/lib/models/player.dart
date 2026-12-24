class RoomPlayer {
  final String id;
  final String name;
  final bool isHost;
  final bool inVoice;
  final bool muted;
  final bool speaking;

  const RoomPlayer({
    required this.id,
    required this.name,
    required this.isHost,
    required this.inVoice,
    required this.muted,
    required this.speaking,
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> json) {
    return RoomPlayer(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Player',
      isHost: json['isHost'] == true,
      inVoice: json['inVoice'] == true,
      muted: json['muted'] == true,
      speaking: json['speaking'] == true,
    );
  }

  RoomPlayer copyWith({bool? speaking, bool? muted, bool? inVoice}) {
    return RoomPlayer(
      id: id,
      name: name,
      isHost: isHost,
      inVoice: inVoice ?? this.inVoice,
      muted: muted ?? this.muted,
      speaking: speaking ?? this.speaking,
    );
  }
}
