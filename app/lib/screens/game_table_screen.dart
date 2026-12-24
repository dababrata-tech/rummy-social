import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/card_model.dart';
import '../models/game_state.dart';
import '../services/socket_service.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/floating_emoji.dart';
import '../widgets/playing_card.dart';
import '../widgets/voice_bar.dart';

class GameTableScreen extends StatefulWidget {
  final AppStrings strings;
  const GameTableScreen({super.key, required this.strings});

  @override
  State<GameTableScreen> createState() => _GameTableScreenState();
}

class _GameTableScreenState extends State<GameTableScreen> {
  final Set<String> _selectedIds = {};
  final List<List<String>> _groups = []; // local card grouping for Indian Rummy declare

  void _openChat() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ChatSheet(strings: widget.strings),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _sendAction(SocketService socket, Map<String, dynamic> action) async {
    final res = await socket.sendGameAction(action);
    if (res['ok'] != true) {
      _toast(res['error']?.toString() ?? 'Action failed');
    } else {
      setState(() => _selectedIds.clear());
    }
  }

  void _groupSelectedCards() {
    if (_selectedIds.isEmpty) return;
    setState(() {
      for (final g in _groups) {
        g.removeWhere((id) => _selectedIds.contains(id));
      }
      _groups.removeWhere((g) => g.isEmpty);
      _groups.add(_selectedIds.toList());
      _selectedIds.clear();
    });
  }

  List<List<String>> _buildDeclareGroups(List<PlayingCardModel> hand, String finishCardId) {
    final remainingIds = hand.map((c) => c.id).where((id) => id != finishCardId).toSet();
    final result = <List<String>>[];
    final used = <String>{};

    for (final g in _groups) {
      final filtered = g.where((id) => remainingIds.contains(id) && !used.contains(id)).toList();
      if (filtered.isNotEmpty) {
        result.add(filtered);
        used.addAll(filtered);
      }
    }
    final leftovers = remainingIds.where((id) => !used.contains(id)).toList();
    if (leftovers.isNotEmpty) result.add(leftovers);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<SocketService>();
    final room = socket.room;
    final game = socket.game;
    final s = widget.strings;

    if (room == null || game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: AppTheme.gold)));
    }

    final myId = socket.myId;
    final isMyTurn = game.currentTurnPlayerId == myId;
    final isRoundOver = game.phase == 'round_over' || game.phase == 'match_over';

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.15,
                colors: [AppTheme.feltLight, AppTheme.feltGreen, AppTheme.feltDark],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Top bar: Exit + Voice + Chat
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () {
                                context.read<VoiceService>().leaveCall();
                                socket.leaveRoom();
                              },
                              icon: const Icon(Icons.exit_to_app_rounded, color: AppTheme.goldSoft),
                            ),
                            Text(
                              s.gameName(game.gameId),
                              style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.goldSoft),
                            ),
                          ],
                        ),
                        VoiceBar(strings: s, onOpenChat: _openChat),
                      ],
                    ),
                  ),

                  // Opponents strip
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      scrollDirection: Axis.horizontal,
                      itemCount: game.players.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final gp = game.players[i];
                        final matches = room.players.where((p) => p.id == gp.id);
                        final rp = matches.isNotEmpty ? matches.first : null;
                        final active = game.currentTurnPlayerId == gp.id;
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black38,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: rp?.speaking == true
                                  ? const Color(0xFF4ADE80)
                                  : active
                                      ? AppTheme.gold
                                      : Colors.white12,
                              width: active || rp?.speaking == true ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    gp.name + (gp.id == myId ? ' (You)' : ''),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  if (rp?.inVoice == true) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      rp!.muted ? Icons.mic_off : Icons.mic,
                                      size: 12,
                                      color: rp.muted ? AppTheme.danger : const Color(0xFF4ADE80),
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                '${s.score}: ${gp.totalScore} • ${gp.cardCount}🃏',
                                style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  const Spacer(),

                  // Center table area
                  if (isRoundOver)
                    _buildRoundOverCard(socket, game, s)
                  else if (game.gameId == 'hazari')
                    _buildHazariCenter(socket, game, s)
                  else
                    _buildDeckCenter(socket, game, isMyTurn, s),

                  const Spacer(),

                  // Turn badge & game-specific action bar
                  if (!isRoundOver) _buildActionBar(socket, game, isMyTurn, s),

                  const SizedBox(height: 8),

                  // Player hand (horizontal fan)
                  Container(
                    height: 118,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    color: Colors.black26,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: game.myHand.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 4),
                      itemBuilder: (_, i) {
                        final card = game.myHand[i];
                        final selected = _selectedIds.contains(card.id);
                        final isWild = game.gameId == 'indian_rummy' &&
                            (card.isJoker || (game.wildRank != null && card.rank == game.wildRank));
                        return Center(
                          child: PlayingCardWidget(
                            card: card,
                            selected: selected,
                            isWild: isWild,
                            width: 60,
                            height: 88,
                            onTap: () {
                              setState(() {
                                if (selected) {
                                  _selectedIds.remove(card.id);
                                } else {
                                  _selectedIds.add(card.id);
                                }
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          FloatingEmojiOverlay(stream: socket.emojiStream.stream),
        ],
      ),
    );
  }

  Widget _buildDeckCenter(SocketService socket, GameViewState game, bool isMyTurn, AppStrings s) {
    final canDraw = isMyTurn && (game.phase == 'draw' || game.phase == 'first_pass');
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: isMyTurn ? AppTheme.gold : Colors.black45,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            isMyTurn ? s.yourTurn : s.waitTurn,
            style: TextStyle(
              color: isMyTurn ? AppTheme.feltDark : Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (game.wildCard != null) ...[
              Column(
                children: [
                  PlayingCardWidget(card: game.wildCard, isWild: true, width: 56, height: 82),
                  const SizedBox(height: 4),
                  Text(s.wildJoker, style: const TextStyle(fontSize: 11, color: AppTheme.goldSoft)),
                ],
              ),
              const SizedBox(width: 20),
            ],
            Column(
              children: [
                PlayingCardWidget(
                  faceDown: true,
                  width: 66,
                  height: 96,
                  onTap: canDraw && game.phase == 'draw'
                      ? () => _sendAction(socket, {'type': 'draw_closed'})
                      : null,
                ),
                const SizedBox(height: 4),
                Text('${s.closedDeck} (${game.closedDeckCount})', style: const TextStyle(fontSize: 11)),
              ],
            ),
            const SizedBox(width: 20),
            Column(
              children: [
                PlayingCardWidget(
                  card: game.openTopCard,
                  width: 66,
                  height: 96,
                  onTap: canDraw && game.openTopCard != null
                      ? () => _sendAction(socket, {'type': 'draw_open'})
                      : null,
                ),
                const SizedBox(height: 4),
                Text(s.openDeck, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ],
        ),
        if (game.gameId == 'gin_rummy' && game.myDeadwood != null) ...[
          const SizedBox(height: 10),
          Text(
            '${s.deadwood}: ${game.myDeadwood}',
            style: const TextStyle(color: AppTheme.goldSoft, fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }

  Widget _buildHazariCenter(SocketService socket, GameViewState game, AppStrings s) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Text(
                s.gameName('hazari'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.goldSoft),
              ),
              const SizedBox(height: 8),
              Text(
                s.isBn
                    ? 'আপনার ১৩টি কার্ড ৩-৩-৩-৪ গ্রুপে সাজান'
                    : 'Split your 13 cards into 3-3-3-4 groups',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textMuted),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => _sendAction(socket, {'type': 'auto_arrange'}),
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text(s.autoArrange),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionBar(SocketService socket, GameViewState game, bool isMyTurn, AppStrings s) {
    final hasOne = _selectedIds.length == 1;
    final selectedOne = hasOne ? _selectedIds.first : null;

    if (game.gameId == 'hazari') {
      return const SizedBox.shrink();
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          if (game.gameId == 'gin_rummy' && isMyTurn && game.phase == 'first_pass')
            ElevatedButton(
              onPressed: () => _sendAction(socket, {'type': 'pass'}),
              child: Text(s.pass),
            ),
          if (isMyTurn && game.phase == 'discard') ...[
            ElevatedButton(
              onPressed: hasOne ? () => _sendAction(socket, {'type': 'discard', 'cardId': selectedOne}) : null,
              child: Text(s.discard),
            ),
            const SizedBox(width: 8),
          ],
          if (game.gameId == 'indian_rummy') ...[
            if (_selectedIds.length >= 2) ...[
              OutlinedButton(
                onPressed: _groupSelectedCards,
                style: OutlinedButton.styleFrom(foregroundColor: AppTheme.goldSoft),
                child: Text(s.group),
              ),
              const SizedBox(width: 8),
            ],
            if (isMyTurn && game.phase == 'discard') ...[
              ElevatedButton(
                onPressed: hasOne
                    ? () {
                        final groups = _buildDeclareGroups(game.myHand, selectedOne!);
                        _sendAction(socket, {
                          'type': 'declare',
                          'finishCardId': selectedOne,
                          'groups': groups,
                        });
                      }
                    : null,
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                child: Text(s.declare),
              ),
              const SizedBox(width: 8),
            ],
            if (isMyTurn)
              OutlinedButton(
                onPressed: () => _sendAction(socket, {'type': 'drop'}),
                style: OutlinedButton.styleFrom(foregroundColor: AppTheme.danger),
                child: Text(s.drop),
              ),
          ],
          if (game.gameId == 'gin_rummy' && isMyTurn && game.phase == 'discard') ...[
            ElevatedButton(
              onPressed: hasOne ? () => _sendAction(socket, {'type': 'knock', 'cardId': selectedOne}) : null,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
              child: Text(s.knock),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: hasOne ? () => _sendAction(socket, {'type': 'gin', 'cardId': selectedOne}) : null,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
              child: Text(s.gin),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRoundOverCard(SocketService socket, GameViewState game, AppStrings s) {
    final matches = game.players.where((p) => p.id == game.winnerId);
    final winner = matches.isNotEmpty ? matches.first : null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Text(
                '🏆 ${s.winner} ${winner?.name ?? '-'}',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.gold),
              ),
              const SizedBox(height: 10),
              ...game.players.map(
                (p) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text('+${p.roundScore}  (${s.score}: ${p.totalScore})',
                          style: const TextStyle(color: AppTheme.goldSoft)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => _sendAction(socket, {'type': 'next_round'}),
                icon: const Icon(Icons.refresh_rounded),
                label: Text(s.nextRound),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
