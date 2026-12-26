import 'dart:math';
import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/game_state.dart';
import '../theme/app_theme.dart';

class _ConfettiPiece {
  final double x; // 0..1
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
  final VoidCallback onNextRound;

  const WinnerCelebrationCard({
    super.key,
    required this.game,
    required this.strings,
    required this.myId,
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

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final matches = widget.game.players.where((p) => p.id == widget.game.winnerId);
    final winner = matches.isNotEmpty ? matches.first : null;
    final iWon = widget.game.winnerId != null && widget.game.winnerId == widget.myId;

    return Stack(
      alignment: Alignment.center,
      children: [
        // Full confetti + card-suit particle shower behind the celebration card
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
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFFFD166), AppTheme.gold, Color(0xFFB8860B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Text(iWon ? '👑' : '🏆', style: const TextStyle(fontSize: 36)),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  iWon
                      ? (s.isBn ? 'অভিনন্দন! আপনি জিতেছেন! 🎉' : 'You Won! 🎉')
                      : '🎊 ${s.winner}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.crimson,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  winner?.name ?? '-',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.blush,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: widget.game.players.map((p) {
                      final isWin = p.id == widget.game.winnerId;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text(isWin ? '🥇 ' : '• ', style: const TextStyle(fontSize: 13)),
                                Text(
                                  p.name,
                                  style: TextStyle(
                                    fontWeight: isWin ? FontWeight.w900 : FontWeight.w600,
                                    color: isWin ? AppTheme.crimson : AppTheme.ink,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '+${p.roundScore}  (${s.score}: ${p.totalScore})',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: widget.onNextRound,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(s.nextRound),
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
