import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../l10n/app_strings.dart';
import '../offline/offline_game_controller.dart';
import '../services/socket_service.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onToggleLang;

  const AuthScreen({
    super.key,
    required this.strings,
    required this.onToggleLang,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  String _avatar = AppConfig.avatars.first;
  bool _isRegister = false;
  bool _busy = false;

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openServerDialog(SocketService socket) async {
    final ctrl = TextEditingController(text: socket.serverUrl);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardSurface,
        title: Text(widget.strings.serverUrl, style: const TextStyle(color: AppTheme.goldSoft)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: 'https://your-server.onrender.com'),
            ),
            const SizedBox(height: 10),
            Text(
              widget.strings.serverTip,
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(widget.strings.cancel),
          ),
          ElevatedButton(
            onPressed: () async {
              await socket.setServerUrl(ctrl.text);
              if (ctx.mounted) Navigator.pop(ctx);
              _showMsg(widget.strings.saved);
            },
            child: Text(widget.strings.save),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final socket = context.read<SocketService>();
    final username = _userCtrl.text.trim();
    final password = _passCtrl.text;
    if (username.length < 3 || password.length < 4) {
      _showMsg(widget.strings.isBn
          ? 'ইউজারনেম (কমপক্ষে ৩ অক্ষর) ও পাসওয়ার্ড (৪+ অক্ষর) দিন'
          : 'Enter username (3+ chars) and password (4+ chars)');
      return;
    }

    setState(() => _busy = true);
    final res = _isRegister
        ? await socket.register(
            username: username,
            password: password,
            displayName: _nameCtrl.text.trim().isEmpty ? username : _nameCtrl.text.trim(),
            avatar: _avatar,
          )
        : await socket.login(username: username, password: password);
    setState(() => _busy = false);

    if (res['ok'] != true) {
      _showMsg(res['error']?.toString() ?? 'Failed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final socket = context.watch<SocketService>();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppTheme.crimsonDark, AppTheme.crimson, AppTheme.ivory],
            stops: [0.0, 0.38, 0.38],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: () => _openServerDialog(socket),
                        icon: const Icon(Icons.dns_rounded, size: 18, color: Colors.white),
                        label: Text(
                          s.playAsGuest,
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                      TextButton(
                        onPressed: widget.onToggleLang,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white70),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        child: Text(s.isBn ? 'EN' : 'বাংলা', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Image.asset('assets/images/joker_icon.jpg', width: 92, height: 92, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      s.appTitle,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Center(
                    child: Text(s.subtitle, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ),
                  const SizedBox(height: 18),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<bool>(
                            segments: [
                              ButtonSegment(value: false, label: Text(s.login)),
                              ButtonSegment(value: true, label: Text(s.register)),
                            ],
                            selected: {_isRegister},
                            onSelectionChanged: (val) => setState(() => _isRegister = val.first),
                          ),
                          const SizedBox(height: 16),

                          if (_isRegister) ...[
                            TextField(
                              controller: _nameCtrl,
                              decoration: InputDecoration(
                                labelText: s.displayName,
                                prefixIcon: const Icon(Icons.badge_rounded, color: AppTheme.gold),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],

                          TextField(
                            controller: _userCtrl,
                            autocorrect: false,
                            decoration: InputDecoration(
                              labelText: s.username,
                              prefixIcon: const Icon(Icons.person_rounded, color: AppTheme.gold),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _passCtrl,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: s.password,
                              prefixIcon: const Icon(Icons.lock_rounded, color: AppTheme.gold),
                            ),
                          ),

                          if (_isRegister) ...[
                            const SizedBox(height: 14),
                            Text(
                              s.pickAvatar,
                              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: AppConfig.avatars.map((emoji) {
                                final selected = _avatar == emoji;
                                return GestureDetector(
                                  onTap: () => setState(() => _avatar = emoji),
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? AppTheme.gold.withValues(alpha: 0.3)
                                          : Colors.black26,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: selected ? AppTheme.gold : Colors.white12,
                                        width: selected ? 2 : 1,
                                      ),
                                    ),
                                    child: Text(emoji, style: const TextStyle(fontSize: 22)),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],

                          const SizedBox(height: 18),
                          ElevatedButton(
                            onPressed: _busy ? null : _submit,
                            child: _busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.feltDark),
                                  )
                                : Text(_isRegister ? s.register : s.login),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              socket.serverUrl,
                              style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      final offline = context.read<OfflineGameController>();
                      offline.attachSound(context.read<SoundService>());
                      offline.startOffline(
                        selectedGameId: 'indian_rummy',
                        playerName: 'You',
                        botCount: 1,
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.crimson,
                      side: const BorderSide(color: AppTheme.crimson, width: 1.5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.smart_toy_rounded),
                    label: Text(s.isBn ? 'অফলাইনে খেলুন (বটের সাথে)' : 'Play Offline vs Bots'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
