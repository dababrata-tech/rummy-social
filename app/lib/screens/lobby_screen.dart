import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';
import '../widgets/game_mode_sheet.dart';
import '../widgets/rules_sheet.dart';
import 'settings_screen.dart';

class LobbyScreen extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onToggleLang;
  final VoidCallback onOpenFriendsTab;
  final VoidCallback onOpenProfileTab;

  const LobbyScreen({
    super.key,
    required this.strings,
    required this.onToggleLang,
    required this.onOpenFriendsTab,
    required this.onOpenProfileTab,
  });

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _codeCtrl = TextEditingController();
  String _selectedGame = 'indian_rummy';
  bool _busy = false;

  static const _games = ['indian_rummy', 'gin_rummy', 'hazari', 'custom'];

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _onCreateRoom() async {
    if (_selectedGame == 'custom') {
      _showMsg(widget.strings.comingSoon);
      return;
    }
    setState(() => _busy = true);
    final res = await context.read<SocketService>().createRoom(gameId: _selectedGame);
    setState(() => _busy = false);
    if (res['ok'] != true) _showMsg(res['error']?.toString() ?? 'Failed');
  }

  Future<void> _onJoinRoom() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length < 4) {
      _showMsg(widget.strings.roomCode);
      return;
    }
    setState(() => _busy = true);
    final res = await context.read<SocketService>().joinRoom(code: code);
    setState(() => _busy = false);
    if (res['ok'] != true) _showMsg(res['error']?.toString() ?? 'Failed');
  }

  Future<void> _onQuickMatch() async {
    if (_selectedGame == 'custom') {
      _showMsg(widget.strings.comingSoon);
      return;
    }
    setState(() => _busy = true);
    final res = await context.read<SocketService>().quickMatch(gameId: _selectedGame);
    setState(() => _busy = false);
    if (res['ok'] != true) _showMsg(res['error']?.toString() ?? 'Failed');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final socket = context.watch<SocketService>();
    final user = socket.currentUser;
    final onlineCount = socket.onlineFriendsCount;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          // Top profile greeting row
          Row(
            children: [
              GestureDetector(
                onTap: widget.onOpenProfileTab,
                child: CircleAvatar(
                  radius: 23,
                  backgroundColor: AppTheme.feltLight,
                  child: Text(user?.avatar ?? '😎', style: const TextStyle(fontSize: 24)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: widget.onOpenProfileTab,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName ?? s.appTitle,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.goldSoft),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: socket.connected ? const Color(0xFF4ADE80) : AppTheme.danger,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            socket.connected ? (user?.playerTag ?? s.connected) : s.offline,
                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              ActionChip(
                avatar: const Icon(Icons.people_rounded, size: 15, color: Color(0xFF4ADE80)),
                label: Text('$onlineCount', style: const TextStyle(fontSize: 11)),
                backgroundColor: Colors.black26,
                onPressed: widget.onOpenFriendsTab,
              ),
              IconButton(
                onPressed: () => RulesSheet.show(context, s, gameId: _selectedGame),
                icon: const Icon(Icons.help_outline_rounded, color: AppTheme.goldSoft, size: 22),
                tooltip: s.isBn ? 'খেলার নিয়ম' : 'Rules',
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SettingsScreen(strings: s, onToggleLang: widget.onToggleLang),
                    ),
                  );
                },
                icon: const Icon(Icons.settings_rounded, color: AppTheme.goldSoft, size: 22),
                tooltip: s.isBn ? 'সেটিংস' : 'Settings',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 18),

          Text(
            s.selectGame,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.goldSoft),
          ),
          const SizedBox(height: 10),

          // Fixed game grid: crisp bright suit symbols + no text truncation
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.18,
            children: _games.map((id) {
              final selected = _selectedGame == id;
              final suitSymbol = id == 'indian_rummy'
                  ? '♠'
                  : id == 'gin_rummy'
                      ? '♥'
                      : id == 'hazari'
                          ? '♦'
                          : '★';
              final badgeColor = id == 'indian_rummy'
                  ? AppTheme.goldSoft
                  : id == 'gin_rummy'
                      ? const Color(0xFFFF6B6B)
                      : id == 'hazari'
                          ? const Color(0xFFFF9F43)
                          : const Color(0xFFC084FC);
              return InkWell(
                onTap: () {
                  setState(() => _selectedGame = id);
                  if (id == 'custom') {
                    _showMsg(s.comingSoon);
                    return;
                  }
                  GameModeSheet.show(context, gameId: id, strings: s);
                },
                borderRadius: BorderRadius.circular(18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: selected
                          ? [AppTheme.gold.withValues(alpha: 0.28), AppTheme.feltGreen.withValues(alpha: 0.9)]
                          : [Colors.black.withValues(alpha: 0.35), Colors.black.withValues(alpha: 0.2)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected ? AppTheme.gold : Colors.white24,
                      width: selected ? 2.2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          suitSymbol,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: badgeColor,
                            height: 1.0,
                          ),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.gameName(id),
                            maxLines: 2,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            s.gameDesc(id),
                            maxLines: 2,
                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),

          if (socket.searchingQuickMatch)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.gold),
                        ),
                        const SizedBox(width: 12),
                        Text(s.searching),
                      ],
                    ),
                    TextButton(
                      onPressed: socket.cancelQuickMatch,
                      child: Text(s.cancel, style: const TextStyle(color: AppTheme.danger)),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            ElevatedButton.icon(
              onPressed: _busy ? null : _onQuickMatch,
              icon: const Icon(Icons.flash_on_rounded),
              label: Text(s.quickMatch),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _onCreateRoom,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.goldSoft,
                side: const BorderSide(color: AppTheme.gold),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.group_add_rounded),
              label: Text(s.createRoom),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 6,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: s.roomCode,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _busy ? null : _onJoinRoom,
                  child: Text(s.joinRoom),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
