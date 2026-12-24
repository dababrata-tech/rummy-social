import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';

class VoiceBar extends StatelessWidget {
  final AppStrings strings;
  final VoidCallback onOpenChat;
  final int unreadCount;

  const VoiceBar({
    super.key,
    required this.strings,
    required this.onOpenChat,
    this.unreadCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final voice = context.watch<VoiceService>();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pillButton(
            icon: voice.inCall ? Icons.call_end : Icons.call,
            label: voice.inCall ? strings.voiceOff : strings.voiceOn,
            color: voice.inCall ? AppTheme.danger : const Color(0xFF16A34A),
            onTap: () {
              if (voice.inCall) {
                voice.leaveCall();
              } else {
                voice.joinCall();
              }
            },
          ),
          if (voice.inCall) ...[
            const SizedBox(width: 6),
            IconButton(
              onPressed: voice.toggleMute,
              tooltip: voice.muted ? strings.unmute : strings.mute,
              icon: Icon(
                voice.muted ? Icons.mic_off : Icons.mic,
                color: voice.muted ? AppTheme.danger : AppTheme.goldSoft,
                size: 20,
              ),
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              padding: EdgeInsets.zero,
            ),
            IconButton(
              onPressed: voice.toggleSpeaker,
              tooltip: strings.speaker,
              icon: Icon(
                voice.speakerOn ? Icons.volume_up : Icons.hearing,
                color: voice.speakerOn ? AppTheme.gold : AppTheme.textMuted,
                size: 20,
              ),
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              padding: EdgeInsets.zero,
            ),
          ],
          const SizedBox(width: 4),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                onPressed: onOpenChat,
                tooltip: strings.chat,
                icon: const Icon(Icons.chat_bubble_rounded, color: AppTheme.goldSoft, size: 20),
                constraints: const BoxConstraints.tightFor(width: 36, height: 36),
                padding: EdgeInsets.zero,
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 2,
                  top: 2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: AppTheme.danger, shape: BoxShape.circle),
                    child: Text(
                      unreadCount > 9 ? '9+' : '$unreadCount',
                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pillButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
