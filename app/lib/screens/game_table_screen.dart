import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/card_model.dart';
import '../models/game_state.dart';
import '../offline/offline_game_controller.dart';
import '../services/socket_service.dart';
import '../services/sound_service.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import '../utils/card_helpers.dart';
import '../widgets/chat_sheet.dart';
import '../widgets/chat_ticker.dart';
import '../widgets/floating_emoji.dart';
import '../widgets/playing_card.dart';
import '../widgets/rules_sheet.dart';
import '../widgets/voice_bar.dart';
import '../widgets/winner_overlay.dart';

class GameTableScreen extends StatefulWidget {
  final AppStrings strings;
  final bool isOffline;
  const GameTableScreen({super.key, required this.strings, this.isOffline = false});

  @override
  State<GameTableScreen> createState() => _GameTableScreenState();
}

class _GameTableScreenState extends State<GameTableScreen> {
  final Set<String> _selectedIds = {};
  final List<String> _cardOrder = []; // stable drag-reordered card sequence
  final List<List<String>> _groups = []; // local card groups for Indian Rummy
  final List<List<String>> _hazariSlots = [[], [], [], []]; // 3-3-3-4 manual builder
  int _activeHazariSlot = 0;
  StreamSubscription<void>? _reconnectSub;

  @override
  void initState() {
    super.initState();
    if (!widget.isOffline) {
      final socket = context.read<SocketService>();
      _reconnectSub = socket.reconnectedStream.stream.listen((_) {
        if (mounted && _groups.isNotEmpty) _syncGroupsNow(socket);
      });
    }
  }

  @override
  void dispose() {
    _reconnectSub?.cancel();
    super.dispose();
  }

  void _syncGroupsNow(SocketService socket) {
    final payload = _groups.map((g) => List<String>.from(g)).toList();
    if (widget.isOffline) {
      context.read<OfflineGameController>().sendAction({
        'type': 'sync_groups',
        'groups': payload,
      });
    } else {
      socket.syncRummyGroups(payload);
    }
  }

  List<PlayingCardModel> _orderedHand(List<PlayingCardModel> hand) {
    final map = {for (final c in hand) c.id: c};
    _cardOrder.removeWhere((id) => !map.containsKey(id));
    for (final c in hand) {
      if (!_cardOrder.contains(c.id)) _cardOrder.add(c.id);
    }
    return _cardOrder.map((id) => map[id]!).toList();
  }

  List<List<PlayingCardModel>> _resolveMyLocalGroups(List<PlayingCardModel> hand) {
    if (_groups.isEmpty) return const [];
    final map = {for (final c in hand) c.id: c};
    final used = <String>{};
    final result = <List<PlayingCardModel>>[];
    for (final g in _groups) {
      final cards = g.map((id) => map[id]).whereType<PlayingCardModel>().toList();
      if (cards.isNotEmpty) {
        result.add(cards);
        used.addAll(cards.map((c) => c.id));
      }
    }
    final ordered = _orderedHand(hand);
    final leftovers = ordered.where((c) => !used.contains(c.id)).toList();
    if (leftovers.isNotEmpty) result.add(leftovers);
    return result;
  }

  void _openChat() {
    context.read<SocketService>().clearUnreadChat();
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
    final sound = context.read<SoundService>();
    final type = action['type']?.toString() ?? '';
    final res = widget.isOffline
        ? context.read<OfflineGameController>().sendAction(action)
        : await socket.sendGameAction(action);
    if (res['ok'] != true) {
      sound.playError();
      _toast(res['error']?.toString() ?? 'Action failed');
    } else {
      if (type.startsWith('draw')) {
        sound.playDraw();
      } else if (type == 'discard') {
        sound.playDiscard();
      } else if (type == 'next_round') {
        _groups.clear();
        _cardOrder.clear();
        for (final s in _hazariSlots) {
          s.clear();
        }
        sound.playDeal();
      } else {
        sound.playTap();
      }
      setState(() => _selectedIds.clear());
    }
  }

  void _groupSelectedCards() {
    if (_selectedIds.isEmpty) return;
    context.read<SoundService>().playTap();
    setState(() {
      for (final g in _groups) {
        g.removeWhere((id) => _selectedIds.contains(id));
      }
      _groups.removeWhere((g) => g.isEmpty);
      _groups.add(_selectedIds.toList());
      _selectedIds.clear();
    });
    _syncGroupsNow(context.read<SocketService>());
  }

  void _clearGroups() {
    context.read<SoundService>().playTap();
    setState(() {
      _groups.clear();
      _selectedIds.clear();
    });
    _syncGroupsNow(context.read<SocketService>());
  }

  void _moveSelectedToGroup(int groupIndex) {
    if (_selectedIds.isEmpty) return;
    context.read<SoundService>().playTap();
    setState(() {
      for (final g in _groups) {
        g.removeWhere((id) => _selectedIds.contains(id));
      }
      if (groupIndex >= 0 && groupIndex < _groups.length) {
        _groups[groupIndex].addAll(_selectedIds);
      } else {
        _groups.add(_selectedIds.toList());
      }
      _groups.removeWhere((g) => g.isEmpty);
      _selectedIds.clear();
    });
    _syncGroupsNow(context.read<SocketService>());
  }

  void _removeSelectedFromGroups() {
    if (_selectedIds.isEmpty) return;
    context.read<SoundService>().playTap();
    setState(() {
      for (final g in _groups) {
        g.removeWhere((id) => _selectedIds.contains(id));
      }
      _groups.removeWhere((g) => g.isEmpty);
      _selectedIds.clear();
    });
    _syncGroupsNow(context.read<SocketService>());
  }

  bool get _hasSelectedInGroup {
    for (final g in _groups) {
      if (g.any((id) => _selectedIds.contains(id))) return true;
    }
    return false;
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

  void _toggleHazariCard(PlayingCardModel card) {
    context.read<SoundService>().playTap();
    setState(() {
      // Remove if already assigned to any slot
      for (final slot in _hazariSlots) {
        if (slot.remove(card.id)) return;
      }
      const maxSizes = [3, 3, 3, 4];
      if (_hazariSlots[_activeHazariSlot].length < maxSizes[_activeHazariSlot]) {
        _hazariSlots[_activeHazariSlot].add(card.id);
        // Auto-advance to next incomplete slot
        if (_hazariSlots[_activeHazariSlot].length >= maxSizes[_activeHazariSlot]) {
          for (int i = 0; i < 4; i++) {
            if (_hazariSlots[i].length < maxSizes[i]) {
              _activeHazariSlot = i;
              break;
            }
          }
        }
      }
    });
  }

  bool get _hazariReady =>
      _hazariSlots[0].length == 3 &&
      _hazariSlots[1].length == 3 &&
      _hazariSlots[2].length == 3 &&
      _hazariSlots[3].length == 4;

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<SocketService>();
    final offline = context.watch<OfflineGameController>();
    final room = widget.isOffline ? offline.room : socket.room;
    final game = widget.isOffline ? offline.game : socket.game;
    final s = widget.strings;

    if (room == null || game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: AppTheme.gold)));
    }

    final myId = widget.isOffline ? OfflineGameController.humanId : socket.myId;
    final isMyTurn = game.currentTurnPlayerId == myId;
    final isRoundOver = game.phase == 'round_over' || game.phase == 'match_over';

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.2,
                colors: [Color(0xFF701022), Color(0xFF470815), Color(0xFF28040C)],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Top bar: Exit + Rules + Voice + Chat
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () {
                                if (widget.isOffline) {
                                  context.read<OfflineGameController>().exitOffline();
                                } else {
                                  context.read<VoiceService>().leaveCall();
                                  socket.leaveRoom();
                                }
                              },
                              icon: const Icon(Icons.exit_to_app_rounded, color: AppTheme.goldSoft),
                            ),
                            IconButton(
                              onPressed: () => RulesSheet.show(context, s, gameId: game.gameId),
                              icon: const Icon(Icons.help_outline_rounded, color: AppTheme.goldSoft),
                              tooltip: s.isBn ? 'খেলার নিয়ম' : 'Rules',
                            ),
                          ],
                        ),
                        if (widget.isOffline)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black38,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4)),
                            ),
                            child: Text(
                              s.isBn ? '🤖 অফলাইন মোড' : '🤖 Offline Mode',
                              style: const TextStyle(color: AppTheme.goldSoft, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          )
                        else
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
                        final offline = rp != null && !rp.connected;
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.black38,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: offline
                                  ? AppTheme.danger
                                  : rp?.speaking == true
                                      ? const Color(0xFF4ADE80)
                                      : active
                                          ? AppTheme.gold
                                          : Colors.white12,
                              width: active || rp?.speaking == true || offline ? 2 : 1,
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
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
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
                                offline
                                    ? (s.isBn ? 'পুনঃসংযোগ হচ্ছে...' : 'Reconnecting...')
                                    : '${s.score}: ${gp.totalScore} • ${gp.cardCount}🃏',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: offline ? const Color(0xFFFFB4B4) : Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 6),

                  // Center table area
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: isRoundOver
                            ? WinnerCelebrationCard(
                                game: game,
                                strings: s,
                                myId: myId,
                                myArrangedGroups: game.gameId == 'indian_rummy'
                                    ? _resolveMyLocalGroups(game.myHand)
                                    : null,
                                onNextRound: () => _sendAction(socket, {'type': 'next_round'}),
                              )
                            : game.gameId == 'hazari'
                                ? _buildHazariCenter(socket, game, s)
                                : game.gameId == 'twenty_nine'
                                    ? _buildTwentyNineCenter(socket, game, isMyTurn, s)
                                    : _buildDeckCenter(socket, game, isMyTurn, s),
                      ),
                    ),
                  ),

                  // Turn badge & action bar
                  if (!isRoundOver) _buildActionBar(socket, game, isMyTurn, s),
                  const SizedBox(height: 6),

                  // Player hand (grouped for Indian Rummy, interactive slots for Hazari)
                  _buildHandArea(game, s),
                ],
              ),
            ),
          ),
          if (!widget.isOffline) ...[
            FloatingEmojiOverlay(stream: socket.emojiStream.stream),
            ChatTickerOverlay(
              stream: socket.chatMessageStream.stream,
              onTap: _openChat,
            ),
          ],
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
                Text('${s.closedDeck} (${game.closedDeckCount})', style: const TextStyle(fontSize: 11, color: Colors.white)),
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
                Text(s.openDeck, style: const TextStyle(fontSize: 11, color: Colors.white)),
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
    final map = {for (final c in game.myHand) c.id: c};
    const maxSizes = [3, 3, 3, 4];

    return Column(
      children: [
        Text(
          s.isBn ? '৩-৩-৩-৪ গ্রুপে কার্ড ট্যাপ করে সাজান' : 'Tap cards to fill 3-3-3-4 groups',
          style: const TextStyle(color: AppTheme.goldSoft, fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: List.generate(4, (slotIdx) {
            final ids = _hazariSlots[slotIdx];
            final cards = ids.map((id) => map[id]).whereType<PlayingCardModel>().toList();
            final active = _activeHazariSlot == slotIdx;
            final combo = cards.length >= 3 ? CardHelpers.evaluateHazariCombo(cards) : '';
            return GestureDetector(
              onTap: () => setState(() => _activeHazariSlot = slotIdx),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black38,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active ? AppTheme.gold : Colors.white24,
                    width: active ? 2 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'G${slotIdx + 1} (${cards.length}/${maxSizes[slotIdx]}) ${combo.isNotEmpty ? "• $combo" : ""}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: active ? AppTheme.gold : AppTheme.goldSoft,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: cards.isEmpty
                          ? [
                              Container(
                                width: 38,
                                height: 54,
                                alignment: Alignment.center,
                                child: const Text('+', style: TextStyle(color: Colors.white38)),
                              ),
                            ]
                          : cards
                              .map((c) => Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                    child: PlayingCardWidget(
                                      card: c,
                                      width: 38,
                                      height: 56,
                                      onTap: () => _toggleHazariCard(c),
                                    ),
                                  ))
                              .toList(),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            ElevatedButton(
              onPressed: _hazariReady
                  ? () => _sendAction(socket, {
                        'type': 'submit_arrangement',
                        'groups': _hazariSlots.map((g) => [...g]).toList(),
                      })
                  : null,
              child: Text(s.isBn ? 'জমা দিন' : 'Submit'),
            ),
            OutlinedButton.icon(
              onPressed: () => _sendAction(socket, {'type': 'auto_arrange'}),
              style: OutlinedButton.styleFrom(foregroundColor: AppTheme.goldSoft),
              icon: const Icon(Icons.auto_awesome_rounded, size: 16),
              label: Text(s.autoArrange),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTwentyNineCenter(
    SocketService socket,
    GameViewState game,
    bool isMyTurn,
    AppStrings s,
  ) {
    final highestBid = (game.raw['highestBid'] as num?)?.toInt() ?? 0;
    final trumpSuit = game.raw['trumpSuit'] as String?;
    final trumpRevealed = game.raw['trumpRevealed'] == true;
    final tricksPlayed = (game.raw['tricksPlayed'] as num?)?.toInt() ?? 0;
    final teamPts = (game.raw['teamPoints'] as List<dynamic>? ?? [0, 0]);
    final trick = (game.raw['trick'] as List<dynamic>? ?? []);
    final suitGlyph = {'S': '♠', 'H': '♥', 'D': '♦', 'C': '♣'};

    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            Chip(
              backgroundColor: Colors.black45,
              label: Text(
                '${s.isBn ? "টিম A" : "Team A"}: ${teamPts[0]}  |  ${s.isBn ? "টিম B" : "Team B"}: ${teamPts[1]}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            Chip(
              backgroundColor: Colors.black45,
              label: Text(
                '${s.isBn ? "বিড" : "Bid"}: ${highestBid == 0 ? "-" : highestBid}  •  ${s.isBn ? "হাত" : "Trick"}: $tricksPlayed/8',
                style: const TextStyle(color: AppTheme.goldSoft, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            if (trumpSuit != null)
              Chip(
                backgroundColor: Colors.white,
                label: Text(
                  '${s.isBn ? "রং" : "Trump"}: ${suitGlyph[trumpSuit] ?? trumpSuit}${trumpRevealed ? "" : " 🔒"}',
                  style: TextStyle(
                    color: (trumpSuit == 'H' || trumpSuit == 'D') ? AppTheme.crimson : AppTheme.ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: isMyTurn ? AppTheme.gold : Colors.black45,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            isMyTurn ? s.yourTurn : s.waitTurn,
            style: TextStyle(
              color: isMyTurn ? AppTheme.ink : Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (game.phase == 'bidding' && isMyTurn) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var b = (highestBid == 0 ? 16 : highestBid + 1); b <= (highestBid == 0 ? 20 : (highestBid + 3).clamp(16, 28)); b++)
                ElevatedButton(
                  onPressed: () => _sendAction(socket, {'type': 'bid', 'value': b}),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    foregroundColor: AppTheme.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    minimumSize: Size.zero,
                  ),
                  child: Text('$b'),
                ),
              OutlinedButton(
                onPressed: () => _sendAction(socket, {'type': 'pass'}),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                ),
                child: Text(s.pass),
              ),
            ],
          ),
        ] else if (game.phase == 'trump_select' && isMyTurn) ...[
          Text(
            s.isBn ? 'গোপন রং (Trump) বেছে নিন' : 'Pick Hidden Trump Suit',
            style: const TextStyle(color: AppTheme.goldSoft, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: ['S', 'H', 'D', 'C'].map((suit) {
              final red = suit == 'H' || suit == 'D';
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ElevatedButton(
                  onPressed: () => _sendAction(socket, {'type': 'select_trump', 'suit': suit}),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: red ? AppTheme.crimson : AppTheme.ink,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  child: Text(suitGlyph[suit]!, style: const TextStyle(fontSize: 22)),
                ),
              );
            }).toList(),
          ),
        ] else if (game.phase == 'playing') ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white24),
            ),
            child: trick.isEmpty
                ? Text(
                    s.isBn ? 'একটি কার্ড খেলে হাত শুরু করুন' : 'Lead a card to start trick',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  )
                : Wrap(
                    spacing: 10,
                    alignment: WrapAlignment.center,
                    children: trick.map((e) {
                      final m = Map<String, dynamic>.from(e as Map);
                      final c = PlayingCardModel.fromJson(Map<String, dynamic>.from(m['card'] as Map));
                      return PlayingCardWidget(card: c, width: 54, height: 80);
                    }).toList(),
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildHandArea(GameViewState game, AppStrings s) {
    final handMap = {for (final c in game.myHand) c.id: c};

    if (game.gameId == 'hazari') {
      final usedIds = _hazariSlots.expand((e) => e).toSet();
      final unassigned = game.myHand.where((c) => !usedIds.contains(c.id)).toList();
      return Container(
        height: 112,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        color: Colors.black26,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: unassigned.length,
          separatorBuilder: (_, __) => const SizedBox(width: 4),
          itemBuilder: (_, i) {
            final card = unassigned[i];
            return Center(
              child: PlayingCardWidget(
                card: card,
                width: 58,
                height: 86,
                onTap: () => _toggleHazariCard(card),
              ),
            );
          },
        ),
      );
    }

    // Indian Rummy with visual group boxes & live badges
    if (game.gameId == 'indian_rummy' && _groups.isNotEmpty) {
      final usedIds = <String>{};
      final displayGroups = <List<PlayingCardModel>>[];
      for (final g in _groups) {
        final cards = g.map((id) => handMap[id]).whereType<PlayingCardModel>().toList();
        if (cards.isNotEmpty) {
          displayGroups.add(cards);
          usedIds.addAll(cards.map((c) => c.id));
        }
      }
      final leftovers = _orderedHand(game.myHand).where((c) => !usedIds.contains(c.id)).toList();
      if (leftovers.isNotEmpty) displayGroups.add(leftovers);

      return Container(
        height: 138,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
        color: Colors.black26,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: displayGroups.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, gi) {
            final grp = displayGroups[gi];
            final type = CardHelpers.classifyRummyGroup(grp, game.wildRank);
            final pts = CardHelpers.rummyGroupPoints(grp, game.wildRank);
            final badgeColor = type == 'pure'
                ? const Color(0xFF22C55E)
                : type == 'impure'
                    ? AppTheme.gold
                    : type == 'set'
                        ? const Color(0xFF60A5FA)
                        : const Color(0xFFFF8585);
            final isUngroupedBucket = gi >= _groups.length;
            final label = isUngroupedBucket
                ? (s.isBn ? 'খোলা (${pts}p)' : 'Free (${pts}p)')
                : type == 'pure'
                    ? 'G${gi + 1} Pure ✓'
                    : type == 'impure'
                        ? 'G${gi + 1} Impure ✓'
                        : type == 'set'
                            ? 'G${gi + 1} Set ✓'
                            : 'G${gi + 1} (${pts}p)';

            return Container(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (_selectedIds.isNotEmpty && !isUngroupedBucket)
                      ? Colors.white
                      : badgeColor.withValues(alpha: 0.75),
                  width: (_selectedIds.isNotEmpty && !isUngroupedBucket) ? 1.8 : 1.1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: badgeColor)),
                      if (_selectedIds.isNotEmpty && !isUngroupedBucket) ...[
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () => _moveSelectedToGroup(gi),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '+',
                              style: TextStyle(color: AppTheme.crimson, fontWeight: FontWeight.w900, fontSize: 11),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 88,
                    width: grp.length * 58.0,
                    child: ReorderableListView.builder(
                      scrollDirection: Axis.horizontal,
                      buildDefaultDragHandles: false,
                      proxyDecorator: (child, _, __) => Material(
                        color: Colors.transparent,
                        child: Transform.scale(scale: 1.06, child: child),
                      ),
                      itemCount: grp.length,
                      onReorder: (oldIdx, newIdx) {
                        if (newIdx > oldIdx) newIdx -= 1;
                        context.read<SoundService>().playTap();
                        setState(() {
                          if (!isUngroupedBucket) {
                            final moved = _groups[gi].removeAt(oldIdx);
                            _groups[gi].insert(newIdx, moved);
                          } else {
                            final movedCard = grp[oldIdx];
                            final targetCard = grp[newIdx];
                            final fromPos = _cardOrder.indexOf(movedCard.id);
                            final toPos = _cardOrder.indexOf(targetCard.id);
                            if (fromPos != -1 && toPos != -1) {
                              _cardOrder.removeAt(fromPos);
                              _cardOrder.insert(toPos, movedCard.id);
                            }
                          }
                        });
                        if (!isUngroupedBucket) {
                          _syncGroupsNow(context.read<SocketService>());
                        }
                      },
                      itemBuilder: (_, ci) {
                        final card = grp[ci];
                        final selected = _selectedIds.contains(card.id);
                        final isWild =
                            card.isJoker || (game.wildRank != null && card.rank == game.wildRank);
                        return ReorderableDelayedDragStartListener(
                          key: ValueKey('grp_${gi}_${card.id}'),
                          index: ci,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Center(
                              child: PlayingCardWidget(
                                card: card,
                                selected: selected,
                                isWild: isWild,
                                width: 54,
                                height: 80,
                                onTap: () {
                                  context.read<SoundService>().playTap();
                                  setState(() {
                                    if (selected) {
                                      _selectedIds.remove(card.id);
                                    } else {
                                      _selectedIds.add(card.id);
                                    }
                                  });
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    }

    // Default horizontal card fan with long-press drag left/right reordering!
    final ordered = _orderedHand(game.myHand);
    return Container(
      height: 124,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      color: Colors.black26,
      child: ReorderableListView.builder(
        scrollDirection: Axis.horizontal,
        buildDefaultDragHandles: false,
        proxyDecorator: (child, _, __) => Material(
          color: Colors.transparent,
          child: Transform.scale(scale: 1.07, child: child),
        ),
        itemCount: ordered.length,
        onReorder: (oldIdx, newIdx) {
          if (newIdx > oldIdx) newIdx -= 1;
          context.read<SoundService>().playTap();
          setState(() {
            final moved = _cardOrder.removeAt(oldIdx);
            _cardOrder.insert(newIdx, moved);
          });
        },
        itemBuilder: (_, i) {
          final card = ordered[i];
          final selected = _selectedIds.contains(card.id);
          final isWild = game.gameId == 'indian_rummy' &&
              (card.isJoker || (game.wildRank != null && card.rank == game.wildRank));
          return ReorderableDelayedDragStartListener(
            key: ValueKey('hand_${card.id}'),
            index: i,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Center(
                child: PlayingCardWidget(
                  card: card,
                  selected: selected,
                  isWild: isWild,
                  width: 60,
                  height: 88,
                  onTap: () {
                    context.read<SoundService>().playTap();
                    setState(() {
                      if (selected) {
                        _selectedIds.remove(card.id);
                      } else {
                        _selectedIds.add(card.id);
                      }
                    });
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionBar(SocketService socket, GameViewState game, bool isMyTurn, AppStrings s) {
    final hasOne = _selectedIds.length == 1;
    final selectedOne = hasOne ? _selectedIds.first : null;

    if (game.gameId == 'hazari') {
      return const SizedBox.shrink();
    }

    if (game.gameId == 'twenty_nine') {
      final trumpRevealed = game.raw['trumpRevealed'] == true;
      final trick = (game.raw['trick'] as List<dynamic>? ?? []);
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isMyTurn && game.phase == 'playing') ...[
            ElevatedButton(
              onPressed: hasOne ? () => _sendAction(socket, {'type': 'play_card', 'cardId': selectedOne}) : null,
              child: Text(s.isBn ? 'কার্ড খেলুন' : 'Play Card'),
            ),
            if (!trumpRevealed && trick.isNotEmpty) ...[
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => _sendAction(socket, {'type': 'reveal_trump'}),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.goldSoft,
                  side: const BorderSide(color: AppTheme.goldSoft),
                ),
                child: Text(s.isBn ? 'রং খুলুন' : 'Reveal Trump'),
              ),
            ],
          ],
        ],
      );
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
            if (_selectedIds.isNotEmpty) ...[
              OutlinedButton(
                onPressed: _groupSelectedCards,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white70),
                ),
                child: Text(s.isBn ? 'নতুন গ্রুপ' : 'New Group'),
              ),
              const SizedBox(width: 8),
            ],
            if (_hasSelectedInGroup) ...[
              OutlinedButton(
                onPressed: _removeSelectedFromGroups,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.goldSoft,
                  side: const BorderSide(color: AppTheme.goldSoft),
                ),
                child: Text(s.isBn ? 'গ্রুপ থেকে সরান' : 'Remove'),
              ),
              const SizedBox(width: 8),
            ],
            if (_groups.isNotEmpty) ...[
              OutlinedButton(
                onPressed: _clearGroups,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Colors.white38),
                ),
                child: Text(s.isBn ? 'সব আনগ্রুপ' : 'Ungroup All'),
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
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFFB4B4),
                  side: const BorderSide(color: Color(0xFFFFB4B4)),
                ),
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
}
