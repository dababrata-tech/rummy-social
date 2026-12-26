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
          // White-on-crimson top header row
          Row(
            children: [
              GestureDetector(
                onTap: widget.onOpenProfileTab,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: CircleAvatar(
                    radius: 21,
                    backgroundColor: AppTheme.blush,
                    child: Text(user?.avatar ?? '😎', style: const TextStyle(fontSize: 22)),
                  ),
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
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: socket.connected ? const Color(0xFF4ADE80) : Colors.amber,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            socket.connected ? (user?.playerTag ?? s.connected) : s.offline,
                            style: const TextStyle(fontSize: 11, color: Colors.white70),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              ActionChip(
                avatar: const Icon(Icons.people_rounded, size: 15, color: Color(0xFF16A34A)),
                label: Text('$onlineCount', style: const TextStyle(fontSize: 11, color: AppTheme.ink, fontWeight: FontWeight.bold)),
                backgroundColor: Colors.white,
                onPressed: widget.onOpenFriendsTab,
              ),
              IconButton(
                onPressed: () => RulesSheet.show(context, s, gameId: _selectedGame),
                icon: const Icon(Icons.help_outline_rounded, color: Colors.white, size: 22),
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
                icon: const Icon(Icons.settings_rounded, color: Colors.white, size: 22),
                tooltip: s.isBn ? 'সেটিংস' : 'Settings',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 18),

          Row(
            children: [
              const Text('🃏 ', style: TextStyle(fontSize: 18)),
              Text(
                s.selectGame,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Playing-Card Styled Game Grid!
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 0.96,
            children: _games.map((id) {
              final selected = _selectedGame == id;
              final rank = id == 'indian_rummy'
                  ? 'A'
                  : id == 'gin_rummy'
                      ? 'Q'
                      : id == 'hazari'
                          ? 'K'
                          : 'J';
              final suitSymbol = id == 'indian_rummy'
                  ? '♠'
                  : id == 'gin_rummy'
                      ? '♥'
                      : id == 'hazari'
                          ? '♦'
                          : '★';
              final suitColor = (id == 'gin_rummy' || id == 'hazari')
                  ? AppTheme.crimson
                  : id == 'custom'
                      ? AppTheme.gold
                      : AppTheme.ink;
              final tilt = id == 'indian_rummy'
                  ? -0.025
                  : id == 'gin_rummy'
                      ? 0.025
                      : id == 'hazari'
                          ? 0.015
                          : -0.015;

              return Transform.rotate(
                angle: selected ? 0 : tilt,
                child: InkWell(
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
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected ? AppTheme.crimson : const Color(0xFFE5D4D2),
                        width: selected ? 2.6 : 1.3,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: selected
                              ? AppTheme.crimson.withValues(alpha: 0.28)
                              : Colors.black.withValues(alpha: 0.12),
                          blurRadius: selected ? 14 : 8,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        // Top-left card corner index
                        Positioned(
                          top: 0,
                          left: 2,
                          child: Column(
                            children: [
                              Text(
                                rank,
                                style: TextStyle(color: suitColor, fontWeight: FontWeight.w900, fontSize: 16, height: 1),
                              ),
                              Text(suitSymbol, style: TextStyle(color: suitColor, fontSize: 14, height: 1.05)),
                            ],
                          ),
                        ),
                        // Bottom-right upside-down mini suit
                        Positioned(
                          bottom: 0,
                          right: 2,
                          child: Transform.rotate(
                            angle: 3.14159,
                            child: Text(suitSymbol, style: TextStyle(color: suitColor.withValues(alpha: 0.65), fontSize: 13)),
                          ),
                        ),
                        // Center emblem + title directly on the card
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                id == 'indian_rummy' ? '🃏' : suitSymbol,
                                style: TextStyle(fontSize: 42, color: suitColor, height: 1.05),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                s.gameName(id),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                s.gameDesc(id),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 10, color: AppTheme.inkMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.crimson),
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
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
              icon: const Icon(Icons.group_add_rounded),
              label: Text(s.createRoom),
            ),
            const SizedBox(height: 12),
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
