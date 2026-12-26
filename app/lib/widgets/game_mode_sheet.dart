import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/user_profile.dart';
import '../offline/offline_game_controller.dart';
import '../services/socket_service.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';

class GameModeSheet extends StatefulWidget {
  final String gameId;
  final AppStrings strings;

  const GameModeSheet({
    super.key,
    required this.gameId,
    required this.strings,
  });

  static void show(BuildContext context, {required String gameId, required AppStrings strings}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => GameModeSheet(gameId: gameId, strings: strings),
    );
  }

  @override
  State<GameModeSheet> createState() => _GameModeSheetState();
}

class _GameModeSheetState extends State<GameModeSheet> {
  int _tab = 0; // 0 = Invite, 1 = Offline
  int _botCount = 1;
  bool _loadingOnline = true;
  List<FriendProfile> _onlineFriends = [];
  List<FriendProfile> _onlineOthers = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadOnline();
  }

  Future<void> _loadOnline() async {
    final socket = context.read<SocketService>();
    if (!socket.connected) {
      if (mounted) setState(() => _loadingOnline = false);
      return;
    }
    final res = await socket.fetchOnlinePlayers();
    if (!mounted) return;
    setState(() {
      _onlineFriends = res['friends'] ?? [];
      _onlineOthers = res['others'] ?? [];
      _loadingOnline = false;
    });
  }

  Future<void> _invitePlayer(FriendProfile target) async {
    setState(() => _busy = true);
    final socket = context.read<SocketService>();
    final s = widget.strings;
    if (socket.room == null) {
      final created = await socket.createRoom(gameId: widget.gameId);
      if (created['ok'] != true) {
        if (mounted) {
          setState(() => _busy = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(created['error']?.toString() ?? 'Failed')),
          );
        }
        return;
      }
    }
    final res = await socket.inviteFriend(target.user.id);
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res['ok'] == true ? '${target.user.displayName}-কে ${s.inviteSent}' : (res['error']?.toString() ?? 'Failed'),
        ),
      ),
    );
  }

  void _startOffline() {
    context.read<SoundService>().playTap();
    final socket = context.read<SocketService>();
    final offline = context.read<OfflineGameController>();
    offline.attachSound(context.read<SoundService>());
    Navigator.pop(context);
    offline.startOffline(
      selectedGameId: widget.gameId,
      playerName: socket.currentUser?.displayName ?? 'You',
      botCount: _botCount,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final bn = s.isBn;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.68,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.gameName(widget.gameId),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.crimson),
              ),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    icon: const Icon(Icons.group_add_rounded, size: 18),
                    label: Text(bn ? 'ইনভাইট (অনলাইন)' : 'Invite (Online)'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.smart_toy_rounded, size: 18),
                    label: Text(bn ? 'অফলাইন (বট)' : 'Offline (Bots)'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (v) => setState(() => _tab = v.first),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: _tab == 0 ? _buildInviteTab(bn, s) : _buildOfflineTab(bn),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInviteTab(bool bn, AppStrings s) {
    final socket = context.read<SocketService>();

    if (_loadingOnline) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.gold));
    }

    return ListView(
      children: [
        // Quick online buttons
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        Navigator.pop(context);
                        await socket.quickMatch(gameId: widget.gameId);
                      },
                icon: const Icon(Icons.flash_on_rounded, size: 18),
                label: Text(s.quickMatch),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        Navigator.pop(context);
                        await socket.createRoom(gameId: widget.gameId);
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.goldSoft,
                  side: const BorderSide(color: AppTheme.gold),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.add_box_outlined, size: 18),
                label: Text(bn ? 'নতুন রুম' : 'New Room'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Online Friends FIRST
        Text(
          bn ? 'অনলাইন বন্ধুরা (${_onlineFriends.length})' : 'Online Friends (${_onlineFriends.length})',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF4ADE80)),
        ),
        const SizedBox(height: 6),
        if (_onlineFriends.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              bn ? 'এখন কোনো বন্ধু অনলাইনে নেই' : 'No friends online right now',
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          )
        else
          ..._onlineFriends.map((p) => _playerTile(p, bn, s)),

        const SizedBox(height: 12),

        // Other Online Players
        Text(
          bn ? 'অন্যান্য অনলাইন প্লেয়ার (${_onlineOthers.length})' : 'Other Online Players (${_onlineOthers.length})',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.goldSoft),
        ),
        const SizedBox(height: 6),
        if (_onlineOthers.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              bn ? 'এই মুহূর্তে আর কোনো প্লেয়ার অনলাইনে নেই' : 'No other players online right now',
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          )
        else
          ..._onlineOthers.map((p) => _playerTile(p, bn, s)),
      ],
    );
  }

  Widget _playerTile(FriendProfile p, bool bn, AppStrings s) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Stack(
          children: [
            CircleAvatar(
              backgroundColor: AppTheme.feltLight,
              child: Text(p.user.avatar, style: const TextStyle(fontSize: 20)),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: const Color(0xFF4ADE80),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.cardSurface, width: 1.5),
                ),
              ),
            ),
          ],
        ),
        title: Text(p.user.displayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(p.user.playerTag, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
        trailing: ElevatedButton(
          onPressed: _busy ? null : () => _invitePlayer(p),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            minimumSize: Size.zero,
          ),
          child: Text(s.invite, style: const TextStyle(fontSize: 12)),
        ),
      ),
    );
  }

  Widget _buildOfflineTab(bool bn) {
    final isRummy = widget.gameId == 'indian_rummy';
    final botDesc = isRummy
        ? (bn ? '১, ২ বা ৩ জন স্মার্ট বট বেছে নিন' : 'Choose 1, 2, or 3 smart bots')
        : widget.gameId == 'gin_rummy'
            ? (bn ? '১ জন স্মার্ট বট (Deadwood, নক ও জিন!)' : '1 smart bot (deadwood, knock & gin)')
            : widget.gameId == 'twenty_nine'
                ? (bn ? '৩ জন স্মার্ট বট (২v২ টিম • বিড ও ট্রাম্প!)' : '3 smart bots (2v2 team • bid & trump)')
                : (bn ? '৩ জন স্মার্ট বট (৪ জনের পূর্ণ রাউন্ড!)' : '3 smart bots (4-player full round)');

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: Text('🤖', style: TextStyle(fontSize: 52))),
        const SizedBox(height: 10),
        Text(
          bn ? 'ইন্টারনেট ছাড়াই খেলুন!' : 'Play without Internet!',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.crimson),
        ),
        const SizedBox(height: 6),
        Text(botDesc, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textMuted, fontSize: 13)),
        if (isRummy) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [1, 2, 3].map((count) {
              final sel = _botCount == count;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ChoiceChip(
                  label: Text(bn ? '$count বট' : '$count Bot${count > 1 ? "s" : ""}'),
                  selected: sel,
                  selectedColor: AppTheme.gold,
                  labelStyle: TextStyle(
                    color: sel ? AppTheme.feltDark : Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  onSelected: (_) => setState(() => _botCount = count),
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 22),
        ElevatedButton.icon(
          onPressed: _startOffline,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(bn ? 'অফলাইনে খেলা শুরু করুন' : 'Start Offline Game'),
        ),
      ],
    );
  }
}
