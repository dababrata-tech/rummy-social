import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';

class ChatSheet extends StatefulWidget {
  final AppStrings strings;
  const ChatSheet({super.key, required this.strings});

  @override
  State<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<ChatSheet> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _send(SocketService socket, String text, {bool quick = false}) {
    if (text.trim().isEmpty) return;
    socket.sendChat(text, isQuickChat: quick);
    if (!quick) _ctrl.clear();
    Future.delayed(const Duration(milliseconds: 80), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<SocketService>();
    final myId = socket.myId;
    final strings = widget.strings;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.62,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: const BoxDecoration(
          color: AppTheme.cardSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
              Text(
                strings.chat,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.crimson),
              ),
              const SizedBox(height: 8),
              // Emoji burst strip
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: strings.emojis.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final e = strings.emojis[i];
                    return ActionChip(
                      label: Text(e, style: const TextStyle(fontSize: 16)),
                      backgroundColor: Colors.black26,
                      onPressed: () => socket.sendEmoji(e),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              // Quick chats
              SizedBox(
                height: 34,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: strings.quickChats.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (_, i) {
                    final q = strings.quickChats[i];
                    return ActionChip(
                      label: Text(q, style: const TextStyle(fontSize: 12)),
                      backgroundColor: AppTheme.feltGreen,
                      onPressed: () => _send(socket, q, quick: true),
                    );
                  },
                ),
              ),
              const Divider(height: 16, color: Colors.white12),
              // Messages
              Expanded(
                child: ListView.builder(
                  controller: _scrollCtrl,
                  itemCount: socket.messages.length,
                  itemBuilder: (_, i) {
                    final m = socket.messages[i];
                    final isMe = m.senderId == myId;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        constraints: const BoxConstraints(maxWidth: 260),
                        decoration: BoxDecoration(
                          color: isMe ? AppTheme.crimson : AppTheme.blush,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            if (!isMe)
                              Text(
                                m.senderName,
                                style: const TextStyle(fontSize: 11, color: AppTheme.crimsonDark, fontWeight: FontWeight.w700),
                              ),
                            Text(m.text, style: TextStyle(fontSize: 14, color: isMe ? Colors.white : AppTheme.ink)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (v) => _send(socket, v),
                      decoration: InputDecoration(
                        hintText: strings.typeMessage,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _send(socket, _ctrl.text),
                    style: IconButton.styleFrom(backgroundColor: AppTheme.gold, foregroundColor: AppTheme.feltDark),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
