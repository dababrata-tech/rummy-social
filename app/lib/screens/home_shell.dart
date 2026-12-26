import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';
import 'friends_screen.dart';
import 'lobby_screen.dart';
import 'profile_screen.dart';

class HomeShell extends StatefulWidget {
  final AppStrings strings;
  final VoidCallback onToggleLang;

  const HomeShell({
    super.key,
    required this.strings,
    required this.onToggleLang,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final socket = context.watch<SocketService>();
    final invite = socket.pendingInvite;
    final reqCount = socket.incomingRequests.length;

    return Scaffold(
      backgroundColor: AppTheme.ivory,
      body: Stack(
        children: [
          // Crisp solid crimson top header band (prevents text overlapping white/red edge)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.of(context).padding.top + 74,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.crimsonDark, AppTheme.crimson],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3))],
              ),
            ),
          ),
          IndexedStack(
            index: _tab,
            children: [
              LobbyScreen(
                strings: s,
                onToggleLang: widget.onToggleLang,
                onOpenFriendsTab: () => setState(() => _tab = 1),
                onOpenProfileTab: () => setState(() => _tab = 2),
              ),
              FriendsScreen(strings: s),
              ProfileScreen(strings: s, onToggleLang: widget.onToggleLang),
            ],
          ),

          // Live Game Invite banner
          if (invite != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 10,
              left: 14,
              right: 14,
              child: Card(
                color: Colors.white,
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: AppTheme.crimson, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Text(invite.from.avatar, style: const TextStyle(fontSize: 28)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.invitedTitle,
                              style: const TextStyle(fontSize: 11, color: AppTheme.crimson, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              '${invite.from.displayName} → ${s.gameName(invite.gameId)}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.ink),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: socket.dismissInvite,
                        child: Text(s.decline, style: const TextStyle(color: AppTheme.inkMuted)),
                      ),
                      ElevatedButton(
                        onPressed: () => socket.acceptInvite(invite),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: Size.zero,
                        ),
                        child: Text(s.joinRoom, style: const TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          if (i == 1) socket.syncFriends();
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.casino_outlined),
            selectedIcon: const Icon(Icons.casino_rounded, color: AppTheme.crimson),
            label: s.tabGames,
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: reqCount > 0,
              label: Text('$reqCount'),
              child: const Icon(Icons.people_outline_rounded),
            ),
            selectedIcon: Badge(
              isLabelVisible: reqCount > 0,
              label: Text('$reqCount'),
              child: const Icon(Icons.people_rounded, color: AppTheme.crimson),
            ),
            label: s.tabFriends,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded, color: AppTheme.crimson),
            label: s.tabProfile,
          ),
        ],
      ),
    );
  }
}
