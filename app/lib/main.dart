import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'l10n/app_strings.dart';
import 'screens/auth_screen.dart';
import 'screens/game_table_screen.dart';
import 'screens/home_shell.dart';
import 'screens/waiting_room_screen.dart';
import 'services/socket_service.dart';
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
        ChangeNotifierProvider(create: (_) => SocketService()..init()),
        ChangeNotifierProxyProvider<SocketService, VoiceService>(
          create: (ctx) => VoiceService(ctx.read<SocketService>()),
          update: (_, socket, previous) => previous ?? VoiceService(socket),
        ),
      ],
      child: MaterialApp(
        title: 'রামি - Rummy',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: Consumer<SocketService>(
          builder: (_, socket, __) {
            if (!socket.initialized) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator(color: AppTheme.gold)),
              );
            }
            if (!socket.isLoggedIn) {
              return AuthScreen(strings: strings, onToggleLang: _toggleLang);
            }
            if (socket.room == null) {
              return HomeShell(strings: strings, onToggleLang: _toggleLang);
            }
            if (socket.room!.status == 'playing' && socket.game != null) {
              return GameTableScreen(strings: strings);
            }
            return WaitingRoomScreen(strings: strings);
          },
        ),
      ),
    );
  }
}
