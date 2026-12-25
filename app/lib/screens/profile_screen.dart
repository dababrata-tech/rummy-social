import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  final AppStrings strings;
  final VoidCallback onToggleLang;

  const ProfileScreen({
    super.key,
    required this.strings,
    required this.onToggleLang,
  });

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _editName(BuildContext context, SocketService socket) async {
    final ctrl = TextEditingController(text: socket.currentUser?.displayName ?? '');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardSurface,
        title: Text(strings.displayName),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(strings.cancel)),
          ElevatedButton(
            onPressed: () async {
              await socket.updateProfile(displayName: ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(strings.save),
          ),
        ],
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(strings: strings, onToggleLang: onToggleLang),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = strings;
    final socket = context.watch<SocketService>();
    final user = socket.currentUser;
    if (user == null) return const SizedBox.shrink();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.tabProfile,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: AppTheme.goldSoft),
              ),
              IconButton(
                onPressed: () => _openSettings(context),
                icon: const Icon(Icons.settings_rounded, color: AppTheme.goldSoft),
                tooltip: s.isBn ? 'সেটিংস' : 'Settings',
              ),
            ],
          ),
          const SizedBox(height: 12),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 38,
                    backgroundColor: AppTheme.feltLight,
                    child: Text(user.avatar, style: const TextStyle(fontSize: 40)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(user.displayName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                      IconButton(
                        onPressed: () => _editName(context, socket),
                        icon: const Icon(Icons.edit_rounded, size: 18, color: AppTheme.goldSoft),
                      ),
                    ],
                  ),
                  Text('@${user.username}', style: const TextStyle(color: AppTheme.textMuted, fontSize: 13)),
                  const SizedBox(height: 8),
                  ActionChip(
                    avatar: const Icon(Icons.copy_rounded, size: 15, color: AppTheme.gold),
                    label: Text('${s.playerId}: ${user.playerTag}', style: const TextStyle(color: AppTheme.goldSoft)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: user.playerTag));
                      _toast(context, s.copied);
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: AppConfig.avatars.map((a) {
                      final selected = user.avatar == a;
                      return GestureDetector(
                        onTap: () => socket.updateProfile(avatar: a),
                        child: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected ? AppTheme.gold.withValues(alpha: 0.3) : Colors.black26,
                            shape: BoxShape.circle,
                            border: Border.all(color: selected ? AppTheme.gold : Colors.white12),
                          ),
                          child: Text(a, style: const TextStyle(fontSize: 18)),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.1,
            children: [
              _statCard(s.gamesPlayed, '${user.stats.gamesPlayed}', Icons.style_rounded),
              _statCard(s.wins, '${user.stats.gamesWon}', Icons.emoji_events_rounded),
              _statCard(s.totalPoints, '${user.stats.totalPoints}', Icons.stars_rounded),
              _statCard(s.winRate, '${user.stats.winRate}%', Icons.trending_up_rounded),
            ],
          ),
          const SizedBox(height: 14),

          OutlinedButton.icon(
            onPressed: () => _openSettings(context),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.goldSoft,
              side: BorderSide(color: AppTheme.gold.withValues(alpha: 0.5)),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: const Icon(Icons.settings_rounded),
            label: Text(s.isBn ? 'সেটিংস, সাউন্ড ও আপডেট' : 'Settings, Sound & Updates'),
          ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.gold, size: 24),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
