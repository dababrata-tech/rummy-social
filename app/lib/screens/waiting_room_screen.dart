import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../services/socket_service.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/chat_ticker.dart';
import '../widgets/floating_emoji.dart';
import '../widgets/rules_sheet.dart';
import '../widgets/voice_bar.dart';

class WaitingRoomScreen extends StatelessWidget {
  final AppStrings strings;

  const WaitingRoomScreen({super.key, required this.strings});

  void _openChat(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChatSheet(strings: strings),
    );
  }

  void _openInviteSheet(BuildContext context, SocketService socket) {
    socket.syncFriends();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final onlineFriends = socket.friends.where((f) => f.isOnline).toList();
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.inviteFriends,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.goldSoft),
                ),
                const SizedBox(height: 12),
                if (onlineFriends.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      strings.isBn ? 'এখন কোনো বন্ধু অনলাইনে নেই' : 'No friends online right now',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.textMuted),
                    ),
                  )
                else
                  ...onlineFriends.map(
                    (f) => ListTile(
                      leading: Text(f.user.avatar, style: const TextStyle(fontSize: 24)),
                      title: Text(f.user.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(f.user.playerTag, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                      trailing: ElevatedButton(
                        onPressed: () async {
                          final res = await socket.inviteFriend(f.user.id);
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  res['ok'] == true ? strings.inviteSent : (res['error']?.toString() ?? 'Failed'),
                                ),
                              ),
                            );
                          }
                        },
                        child: Text(strings.invite),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<SocketService>();
    final room = socket.room;
    if (room == null) return const SizedBox.shrink();

    final isHost = socket.myId == room.hostId;
    final canStart = isHost && room.players.length >= room.minPlayers;

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppTheme.crimsonDark, AppTheme.crimson, AppTheme.ivory],
                stops: [0.0, 0.36, 0.36],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () {
                                context.read<VoiceService>().leaveCall();
                                socket.leaveRoom();
                              },
                              icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.goldSoft),
                            ),
                            IconButton(
                              onPressed: () => RulesSheet.show(context, strings, gameId: room.gameId),
                              icon: const Icon(Icons.help_outline_rounded, color: AppTheme.goldSoft),
                              tooltip: strings.isBn ? 'খেলার নিয়ম' : 'Rules',
                            ),
                          ],
                        ),
                        VoiceBar(strings: strings, onOpenChat: () => _openChat(context)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      strings.gameName(room.gameId),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppTheme.goldSoft),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(strings.roomCode, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                                Text(
                                  room.code,
                                  style: const TextStyle(
                                    fontSize: 25,
                                    letterSpacing: 3,
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.gold,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                IconButton(
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: room.code));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(strings.copied)),
                                    );
                                  },
                                  icon: const Icon(Icons.copy_rounded, color: AppTheme.goldSoft),
                                  tooltip: strings.copyCode,
                                ),
                                ElevatedButton.icon(
                                  onPressed: () => _openInviteSheet(context, socket),
                                  icon: const Icon(Icons.person_add_rounded, size: 16),
                                  label: Text(strings.invite),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView.separated(
                        itemCount: room.players.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final p = room.players[i];
                          return ListTile(
                            tileColor: Colors.black26,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: p.speaking ? const Color(0xFF4ADE80) : Colors.white12,
                                width: p.speaking ? 2 : 1,
                              ),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.feltLight,
                              child: Text(
                                p.name.isNotEmpty ? p.name[0].toUpperCase() : 'P',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.goldSoft),
                              ),
                            ),
                            title: Row(
                              children: [
                                Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                if (!p.connected) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    strings.isBn ? '(পুনঃসংযোগ...)' : '(Reconnecting...)',
                                    style: const TextStyle(fontSize: 11, color: AppTheme.gold),
                                  ),
                                ],
                                if (p.isHost) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppTheme.gold.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(strings.host, style: const TextStyle(fontSize: 10, color: AppTheme.goldSoft)),
                                  ),
                                ],
                              ],
                            ),
                            trailing: p.inVoice
                                ? Icon(
                                    p.muted ? Icons.mic_off : Icons.mic,
                                    color: p.muted ? AppTheme.danger : const Color(0xFF4ADE80),
                                  )
                                : const Icon(Icons.headset_off, color: Colors.white24, size: 18),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${room.players.length} / ${room.maxPlayers}  •  ${strings.waitingPlayers}',
                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 10),
                    if (isHost)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: canStart
                              ? () async {
                                  final res = await socket.startGame();
                                  if (res['ok'] != true && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(res['error']?.toString() ?? 'Cannot start')),
                                    );
                                  }
                                }
                              : null,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(strings.startGame),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          FloatingEmojiOverlay(stream: socket.emojiStream.stream),
          ChatTickerOverlay(
            stream: socket.chatMessageStream.stream,
            onTap: () => _openChat(context),
          ),
        ],
      ),
    );
  }
}
