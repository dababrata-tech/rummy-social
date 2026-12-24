import 'dart:async';
import 'package:flutter/material.dart';
import '../models/chat_message.dart';

class FloatingEmojiOverlay extends StatefulWidget {
  final Stream<EmojiBurst> stream;
  const FloatingEmojiOverlay({super.key, required this.stream});

  @override
  State<FloatingEmojiOverlay> createState() => _FloatingEmojiOverlayState();
}

class _FloatingEmojiOverlayState extends State<FloatingEmojiOverlay> {
  final List<EmojiBurst> _active = [];
  StreamSubscription<EmojiBurst>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.stream.listen((burst) {
      setState(() => _active.add(burst));
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _active.removeWhere((b) => b.id == burst.id));
        }
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: _active.asMap().entries.map((entry) {
          final idx = entry.key;
          final burst = entry.value;
          return Positioned(
            right: 20 + (idx % 3) * 32.0,
            top: 90 + (idx % 4) * 28.0,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(burst.id),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1800),
              builder: (_, t, child) {
                return Opacity(
                  opacity: (1 - t).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, -60 * t),
                    child: child,
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(burst.emoji, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 4),
                    Text(burst.senderName, style: const TextStyle(fontSize: 11, color: Colors.white)),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
