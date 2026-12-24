class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final bool isQuickChat;
  final int timestamp;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.isQuickChat,
    required this.timestamp,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      senderId: json['senderId'] as String,
      senderName: json['senderName'] as String? ?? 'Player',
      text: json['text'] as String? ?? '',
      isQuickChat: json['isQuickChat'] == true,
      timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
    );
  }
}

class EmojiBurst {
  final String id;
  final String senderName;
  final String emoji;

  const EmojiBurst({
    required this.id,
    required this.senderName,
    required this.emoji,
  });
}
