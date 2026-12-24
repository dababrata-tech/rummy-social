import 'package:flutter/material.dart';
import '../models/card_model.dart';
import '../theme/app_theme.dart';

class PlayingCardWidget extends StatelessWidget {
  final PlayingCardModel? card;
  final bool faceDown;
  final bool selected;
  final bool isWild;
  final double width;
  final double height;
  final VoidCallback? onTap;

  const PlayingCardWidget({
    super.key,
    this.card,
    this.faceDown = false,
    this.selected = false,
    this.isWild = false,
    this.width = 56,
    this.height = 82,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final child = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      transform: Matrix4.translationValues(0, selected ? -12 : 0, 0),
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: faceDown ? AppTheme.feltLight : const Color(0xFFFDFBF5),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: selected
              ? AppTheme.gold
              : isWild
                  ? const Color(0xFFF59E0B)
                  : Colors.black26,
          width: selected || isWild ? 2.2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: selected ? AppTheme.gold.withValues(alpha: 0.45) : Colors.black45,
            blurRadius: selected ? 8 : 4,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: faceDown || card == null ? _buildBack() : _buildFace(card!),
    );

    if (onTap == null) return child;
    return GestureDetector(onTap: onTap, child: child);
  }

  Widget _buildBack() {
    return Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: const LinearGradient(
          colors: [Color(0xFF14532D), Color(0xFF064E3B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.65), width: 1),
      ),
      child: const Center(
        child: Text('❖', style: TextStyle(color: AppTheme.goldSoft, fontSize: 18)),
      ),
    );
  }

  Widget _buildFace(PlayingCardModel c) {
    final color = c.isJoker
        ? const Color(0xFF7C3AED)
        : c.isRed
            ? const Color(0xFFC81E1E)
            : const Color(0xFF111827);

    return Stack(
      children: [
        Positioned(
          top: 4,
          left: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                c.rankLabel,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: width * 0.24,
                  height: 1.0,
                ),
              ),
              Text(
                c.suitSymbol,
                style: TextStyle(color: color, fontSize: width * 0.22, height: 1.05),
              ),
            ],
          ),
        ),
        Center(
          child: Text(
            c.isJoker ? '🃏' : c.suitSymbol,
            style: TextStyle(color: color, fontSize: width * 0.42),
          ),
        ),
        if (isWild)
          Positioned(
            bottom: 3,
            right: 3,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'J',
                style: TextStyle(color: Colors.black, fontSize: 8, fontWeight: FontWeight.bold),
              ),
            ),
          ),
      ],
    );
  }
}
