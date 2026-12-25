import 'dart:async';
import 'package:flutter/material.dart';
import '../models/chat_message.dart';
import '../theme/app_theme.dart';

class ChatTickerOverlay extends StatefulWidget {
  final Stream<ChatMessage> stream;
  final VoidCallback onTap;

  const ChatTickerOverlay({
    super.key,
    required this.stream,
    required this.onTap,
  });

  @override
  State<ChatTickerOverlay> createState() => _ChatTickerOverlayState();
}

class _ChatTickerOverlayState extends State<ChatTickerOverlay> {
  ChatMessage? _latest;
  StreamSubscription<ChatMessage>? _sub;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _sub = widget.stream.listen((msg) {
      if (!mounted) return;
      setState(() => _latest = msg);
      _hideTimer?.cancel();
      _hideTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _latest = null);
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _hideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final msg = _latest;
    if (msg == null) return const SizedBox.shrink();

    return Positioned(
      left: 14,
      right: 14,
      top: MediaQuery.of(context).padding.top + 62,
      child: GestureDetector(
        onTap: () {
          setState(() => _latest = null);
          widget.onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: AppTheme.cardSurface.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.gold.withValues(alpha: 0.6)),
            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 3))],
          ),
          child: Row(
            children: [
              const Icon(Icons.chat_bubble_rounded, size: 15, color: AppTheme.gold),
              const SizedBox(width: 8),
              Text(
                '${msg.senderName}: ',
                style: const TextStyle(color: AppTheme.goldSoft, fontWeight: FontWeight.w800, fontSize: 12),
              ),
              Expanded(
                child: Text(
                  msg.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
