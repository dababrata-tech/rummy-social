import 'dart:math';
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/card_model.dart';
import '../models/game_state.dart';
import '../theme/app_theme.dart';
import '../utils/card_helpers.dart';
import 'playing_card.dart';

class _ConfettiPiece {
  final double x;
  final double speed;
  final double delay;
  final double drift;
  final double size;
  final double rotSpeed;
  final Color color;
  final String? suit;

  const _ConfettiPiece({
    required this.x,
    required this.speed,
    required this.delay,
    required this.drift,
    required this.size,
    required this.rotSpeed,
    required this.color,
    this.suit,
  });
}

class WinnerCelebrationCard extends StatefulWidget {
  final GameViewState game;
  final AppStrings strings;
  final String? myId;
  final List<List<PlayingCardModel>>? myArrangedGroups;
  final VoidCallback onNextRound;

  const WinnerCelebrationCard({
    super.key,
    required this.game,
    required this.strings,
    required this.myId,
    this.myArrangedGroups,
    required this.onNextRound,
  });

  @override
  State<WinnerCelebrationCard> createState() => _WinnerCelebrationCardState();
}

class _WinnerCelebrationCardState extends State<WinnerCelebrationCard>
    with TickerProviderStateMixin {
  late final AnimationController _confettiCtrl;
  late final AnimationController _pulseCtrl;
  late final List<_ConfettiPiece> _pieces;

  @override
  void initState() {
    super.initState();
    final rng = Random(42);
    const colors = [
      AppTheme.crimson,
      AppTheme.gold,
      Colors.white,
      Color(0xFFFF6B6B),
      Color(0xFF1F1618),
      Color(0xFF22C55E),
    ];
    const suits = ['♠', '♥', '♦', '♣', '★', null, null];
    _pieces = List.generate(46, (_) {
      return _ConfettiPiece(
        x: rng.nextDouble(),
        speed: 0.45 + rng.nextDouble() * 0.65,
        delay: rng.nextDouble() * 0.5,
        drift: (rng.nextDouble() - 0.5) * 0.14,
        size: 8 + rng.nextDouble() * 10,
        rotSpeed: (rng.nextDouble() - 0.5) * 10,
        color: colors[rng.nextInt(colors.length)],
        suit: suits[rng.nextInt(suits.length)],
      );
    });

    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _confettiCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Map<String, List<PlayingCardModel>> _extractRevealedHands() {
    final result = <String, List<PlayingCardModel>>{};
    dynamic rawHands = widget.game.raw['revealedHands'];
    if (rawHands == null && widget.game.raw['declarationInfo'] is Map) {
      rawHands = (widget.game.raw['declarationInfo'] as Map)['revealedHands'];
    }
    if (rawHands == null && widget.game.raw['showdown'] is Map) {
      rawHands = (widget.game.raw['showdown'] as Map)['revealedHands'];
    }
    if (rawHands is Map) {
      rawHands.forEach((key, value) {
        if (value is List) {
          result[key.toString()] = value
              .map((e) => PlayingCardModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      });
    }
    return result;
  }

  Map<String, List<List<PlayingCardModel>>> _extractRevealedGroups() {
    final result = <String, List<List<PlayingCardModel>>>{};
    dynamic rawGroups = widget.game.raw['revealedGroups'];
    if (rawGroups == null && widget.game.raw['declarationInfo'] is Map) {
      rawGroups = (widget.game.raw['declarationInfo'] as Map)['revealedGroups'];
    }
    if (rawGroups is Map) {
      rawGroups.forEach((key, value) {
        if (value is List) {
          final parsed = <List<PlayingCardModel>>[];
          for (final g in value) {
            if (g is List) {
              parsed.add(
                g.map((e) => PlayingCardModel.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
              );
            }
          }
          if (parsed.isNotEmpty) result[key.toString()] = parsed;
        }
      });
    }
    // Server's revealedGroups is the single source of truth (matches scored result for ALL players).
    // Only fall back to local arranged groups if the server payload omitted my entry.
    if (widget.myId != null &&
        !result.containsKey(widget.myId!) &&
        widget.myArrangedGroups != null &&
        widget.myArrangedGroups!.isNotEmpty) {
      result[widget.myId!] = widget.myArrangedGroups!;
    }
    return result;
  }

  Map<String, Map<String, dynamic>> _extractRevealedGroupMeta() {
    final result = <String, Map<String, dynamic>>{};
    dynamic rawMeta = widget.game.raw['revealedGroupMeta'];
    if (rawMeta == null && widget.game.raw['declarationInfo'] is Map) {
      rawMeta = (widget.game.raw['declarationInfo'] as Map)['revealedGroupMeta'];
    }
    if (rawMeta is Map) {
      rawMeta.forEach((key, value) {
        if (value is Map) result[key.toString()] = Map<String, dynamic>.from(value);
      });
    }
    return result;
  }

  void _showAllCardsSheet(BuildContext context, Map<String, List<PlayingCardModel>> hands) {
    final s = widget.strings;
    final wildRank = widget.game.wildRank;
    final revealedGroups = _extractRevealedGroups();
    final revealedMeta = _extractRevealedGroupMeta();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.75,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 12),
              Text(
                s.isBn ? '🃏 সবার শেষ কার্ড (গ্রুপ অনুযায়ী)' : '🃏 All Players’ Cards (Grouped)',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.crimson),
              ),
              const Divider(height: 18),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                  itemCount: widget.game.players.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final p = widget.game.players[i];
                    final groups = revealedGroups[p.id];
                    final cards = hands[p.id] ?? [];
                    final isWin = p.id == widget.game.winnerId;
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isWin ? const Color(0xFFFFF8E1) : AppTheme.ivory,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isWin ? AppTheme.gold : AppTheme.crimson.withValues(alpha: 0.2),
                          width: isWin ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${isWin ? "👑 " : ""}${p.name}${p.id == widget.myId ? " (You)" : ""}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: isWin ? AppTheme.crimson : AppTheme.ink,
                                ),
                              ),
                              Text(
                                '+${p.roundScore} (${s.score}: ${p.totalScore})',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.inkMuted),
                              ),
                            ],
                          ),
                          if (!isWin &&
                              !p.dropped &&
                              widget.game.gameId == 'indian_rummy' &&
                              revealedMeta[p.id]?['hasPure'] == false) ...[
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppTheme.blush,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.crimson.withValues(alpha: 0.45)),
                              ),
                              child: Text(
                                s.isBn
                                    ? (widget.game.raw['isGDeclare'] == true
                                        ? 'পিউর সিকুয়েন্স নেই → ৮০ × ২ = ১৬০ পয়েন্ট'
                                        : 'পিউর সিকুয়েন্স নেই → ৮০ পয়েন্ট')
                                    : (widget.game.raw['isGDeclare'] == true
                                        ? 'No Pure Sequence → 80 × 2 = 160 pts'
                                        : 'No Pure Sequence → 80 pts'),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.crimsonDark,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          if (groups != null && groups.isNotEmpty && widget.game.gameId == 'indian_rummy')
                            SizedBox(
                              height: 92,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: groups.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 8),
                                itemBuilder: (_, gi) {
                                  final grp = groups[gi];
                                  final pMeta = revealedMeta[p.id];
                                  final metaTypes = (pMeta?['types'] as List<dynamic>?);
                                  final metaPts = (pMeta?['points'] as List<dynamic>?);
                                  final type = (metaTypes != null && gi < metaTypes.length)
                                      ? metaTypes[gi].toString()
                                      : CardHelpers.classifyRummyGroup(grp, wildRank);
                                  final pts = (metaPts != null && gi < metaPts.length)
                                      ? (metaPts[gi] as num).toInt()
                                      : CardHelpers.rummyGroupPoints(grp, wildRank);
                                  final badgeColor = type == 'pure'
                                      ? const Color(0xFF15803D)
                                      : type == 'impure'
                                          ? const Color(0xFFB45309)
                                          : type == 'set'
                                              ? const Color(0xFF1D4ED8)
                                              : AppTheme.crimson;
                                  final label = type == 'pure'
                                      ? 'Pure ✓'
                                      : type == 'impure'
                                          ? 'Impure ✓'
                                          : type == 'set'
                                              ? 'Set ✓'
                                              : type == 'invalid'
                                                  ? (s.isBn ? 'ভুল গ্রুপ ${pts}p' : 'Invalid ${pts}p')
                                                  : (s.isBn ? 'খোলা ${pts}p' : 'Open ${pts}p');
                                  return Container(
                                    padding: const EdgeInsets.fromLTRB(5, 3, 5, 4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: badgeColor, width: 1.2),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          label,
                                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: badgeColor),
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: grp.map((c) {
                                            final isWild = c.isJoker || (wildRank != null && c.rank == wildRank);
                                            return Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 1.5),
                                              child: PlayingCardWidget(card: c, isWild: isWild, width: 42, height: 60),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            )
                          else if (cards.isEmpty)
                            Text(
                              s.isBn ? 'কার্ড পাওয়া যায়নি' : 'No cards available',
                              style: const TextStyle(fontSize: 12, color: AppTheme.inkMuted),
                            )
                          else
                            SizedBox(
                              height: 68,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: cards.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 4),
                                itemBuilder: (_, ci) {
                                  final c = cards[ci];
                                  final isWild = widget.game.gameId == 'indian_rummy' &&
                                      (c.isJoker || (wildRank != null && c.rank == wildRank));
                                  return PlayingCardWidget(card: c, isWild: isWild, width: 44, height: 64);
                                },
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final isMatchOver = widget.game.phase == 'match_over';
    final isG = widget.game.raw['isGDeclare'] == true;
    final bustedIds = ((widget.game.raw['bustedPlayerIds'] as List<dynamic>?) ?? [])
        .map((e) => e.toString())
        .toSet();
    final matchWinnerId = widget.game.raw['matchWinnerId']?.toString() ?? widget.game.winnerId;

    final roundWinnerMatch = widget.game.players.where((p) => p.id == widget.game.winnerId);
    final roundWinner = roundWinnerMatch.isNotEmpty ? roundWinnerMatch.first : null;
    final matchWinnerMatch = widget.game.players.where((p) => p.id == matchWinnerId);
    final matchWinner = matchWinnerMatch.isNotEmpty ? matchWinnerMatch.first : roundWinner;
    final iWon = widget.game.winnerId != null && widget.game.winnerId == widget.myId;
    final revealedHands = _extractRevealedHands();

    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _confettiCtrl,
              builder: (_, __) => CustomPaint(
                painter: _ConfettiPainter(_pieces, _confettiCtrl.value),
              ),
            ),
          ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.7, end: 1.0),
          duration: const Duration(milliseconds: 480),
          curve: Curves.elasticOut,
          builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.gold, width: 3),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.gold.withValues(alpha: 0.45),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
                const BoxShadow(color: Colors.black38, blurRadius: 16, offset: Offset(0, 8)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1.12).animate(
                    CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
                  ),
                  child: Container(
                    width: 66,
                    height: 66,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFFFD166), AppTheme.gold, Color(0xFFB8860B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Text(iWon ? '👑' : '🏆', style: const TextStyle(fontSize: 34)),
                  ),
                ),
                const SizedBox(height: 8),
                if (isG)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.crimson,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      s.isBn ? '🔥 G ডিক্লেয়ার! পয়েন্ট ডাবল (×2)' : '🔥 G Declare! Double Penalty (×2)',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                    ),
                  ),
                Text(
                  isMatchOver
                      ? (s.isBn ? '🏁 ম্যাচ শেষ! (২৫০+)' : '🏁 Match Over! (250+)')
                      : iWon
                          ? (s.isBn ? 'অভিনন্দন! আপনি জিতেছেন! 🎉' : 'You Won! 🎉')
                          : '🎊 ${s.winner}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppTheme.crimson),
                ),
                Text(
                  (isMatchOver ? matchWinner?.name : roundWinner?.name) ?? '-',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppTheme.ink),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.blush,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: widget.game.players.map((p) {
                      final isWin = p.id == widget.game.winnerId;
                      final busted = bustedIds.contains(p.id);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text(busted ? '❌ ' : (isWin ? '🥇 ' : '• '), style: const TextStyle(fontSize: 13)),
                                Text(
                                  p.name,
                                  style: TextStyle(
                                    fontWeight: isWin || busted ? FontWeight.w900 : FontWeight.w600,
                                    color: busted
                                        ? AppTheme.danger
                                        : isWin
                                            ? AppTheme.crimson
                                            : AppTheme.ink,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '+${p.roundScore}  (${s.score}: ${p.totalScore}${busted ? " • OUT" : ""})',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: busted ? AppTheme.danger : AppTheme.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                if (revealedHands.isNotEmpty) ...[
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _showAllCardsSheet(context, revealedHands),
                      icon: const Icon(Icons.visibility_rounded, size: 18),
                      label: Text(s.isBn ? 'সবার কার্ড দেখুন' : 'View All Cards'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: widget.onNextRound,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(isMatchOver ? (s.isBn ? 'নতুন ম্যাচ' : 'New Match') : s.nextRound),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiPiece> pieces;
  final double progress;

  _ConfettiPainter(this.pieces, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in pieces) {
      final t = ((progress * p.speed + p.delay) % 1.0);
      final x = (p.x + sin(t * pi * 2) * p.drift) * size.width;
      final y = t * (size.height + 40) - 20;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * p.rotSpeed);

      if (p.suit != null) {
        final tp = TextPainter(
          text: TextSpan(
            text: p.suit,
            style: TextStyle(color: p.color, fontSize: p.size + 4, fontWeight: FontWeight.bold),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      } else {
        paint.color = p.color;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.55),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
