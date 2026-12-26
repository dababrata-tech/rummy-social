import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'l10n/app_strings.dart';
import 'offline/offline_game_controller.dart';
import 'screens/auth_screen.dart';
import 'screens/game_table_screen.dart';
import 'screens/home_shell.dart';
import 'screens/waiting_room_screen.dart';
import 'services/socket_service.dart';
import 'services/sound_service.dart';
import 'services/update_service.dart';
import 'services/voice_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RummyApp());
}

class RummyApp extends StatefulWidget {
  const RummyApp({super.key});

  @override
  State<RummyApp> createState() => _RummyAppState();
}

class _RummyAppState extends State<RummyApp> {
  AppLang _lang = AppLang.bn;

  void _toggleLang() {
    setState(() {
      _lang = _lang == AppLang.bn ? AppLang.en : AppLang.bn;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(_lang);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SoundService()),
        ChangeNotifierProvider(create: (_) => UpdateService()),
        ChangeNotifierProvider(create: (_) => OfflineGameController()),
        ChangeNotifierProvider(create: (_) => SocketService()..init()),
        ChangeNotifierProxyProvider<SocketService, VoiceService>(
          create: (ctx) => VoiceService(ctx.read<SocketService>()),
          update: (_, socket, previous) => previous ?? VoiceService(socket),
        ),
      ],
      child: _AppBridge(
        strings: strings,
        onToggleLang: _toggleLang,
      ),
    );
  }
}

class _AppBridge extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onToggleLang;

  const _AppBridge({required this.strings, required this.onToggleLang});

  @override
  State<_AppBridge> createState() => _AppBridgeState();
}

class _AppBridgeState extends State<_AppBridge> {
  StreamSubscription<String>? _soundSub;
  StreamSubscription<void>? _reconSub;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    final socket = context.read<SocketService>();
    final sound = context.read<SoundService>();
    final voice = context.read<VoiceService>();
    final updater = context.read<UpdateService>();

    _soundSub = socket.soundEventStream.stream.listen((evt) {
      switch (evt) {
        case 'chat':
          sound.playChat();
          break;
        case 'invite':
          sound.playInvite();
          break;
        case 'deal':
          sound.playDeal();
          break;
        case 'win':
          sound.playWin();
          break;
        case 'turn':
          sound.playTurn();
          break;
      }
    });

    _reconSub = socket.reconnectedStream.stream.listen((_) {
      voice.rejoinAfterReconnect();
    });

    // Background update check on startup
    _updateTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) updater.checkForUpdate(socket.serverUrl);
    });
  }

  @override
  void dispose() {
    _soundSub?.cancel();
    _reconSub?.cancel();
    _updateTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return MaterialApp(
      title: 'রামি - Rummy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: Consumer2<SocketService, OfflineGameController>(
        builder: (_, socket, offline, __) {
          if (offline.active) {
            return GameTableScreen(strings: strings, isOffline: true);
          }
          if (!socket.initialized) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator(color: AppTheme.gold)),
            );
          }
          if (!socket.isLoggedIn) {
            return AuthScreen(strings: strings, onToggleLang: widget.onToggleLang);
          }
          if (socket.room == null) {
            return HomeShell(strings: strings, onToggleLang: widget.onToggleLang);
          }
          if (socket.room!.status == 'playing' && socket.game != null) {
            return GameTableScreen(strings: strings);
          }
          return WaitingRoomScreen(strings: strings);
        },
      ),
    );
  }
}
