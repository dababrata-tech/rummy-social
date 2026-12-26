import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/user_profile.dart';
import '../services/socket_service.dart';
import '../theme/app_theme.dart';

class FriendsScreen extends StatefulWidget {
  final AppStrings strings;
  const FriendsScreen({super.key, required this.strings});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _searchCtrl = TextEditingController();
  List<SearchUserResult> _results = [];
  bool _searching = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      setState(() => _results = []);
      return;
    }
    setState(() => _searching = true);
    final res = await context.read<SocketService>().searchUsers(q);
    if (mounted) {
      setState(() {
        _results = res;
        _searching = false;
      });
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'online':
        return const Color(0xFF4ADE80);
      case 'in_room':
        return AppTheme.gold;
      case 'playing':
        return const Color(0xFF60A5FA);
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(String status, AppStrings s) {
    switch (status) {
      case 'online':
        return s.statusOnline;
      case 'in_room':
        return s.statusInRoom;
      case 'playing':
        return s.statusPlaying;
      default:
        return s.statusOffline;
    }
  }

  Future<void> _inviteFriend(SocketService socket, FriendProfile friend) async {
    if (socket.room == null) {
      final created = await socket.createRoom(gameId: 'indian_rummy');
      if (created['ok'] != true) {
        _toast(created['error']?.toString() ?? 'Could not create room');
        return;
      }
    }
    final res = await socket.inviteFriend(friend.user.id);
    _toast(res['ok'] == true ? widget.strings.inviteSent : (res['error']?.toString() ?? 'Failed'));
  }

  void _openDM(FriendProfile friend) {
    final socket = context.read<SocketService>();
    socket.loadDMHistory(friend.user.id);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DirectChatSheet(friend: friend, strings: widget.strings),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    final socket = context.watch<SocketService>();

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async => socket.syncFriends(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              s.tabFriends,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
            ),
            const SizedBox(height: 22),

            // Search bar
            TextField(
              controller: _searchCtrl,
              onChanged: _search,
              decoration: InputDecoration(
                hintText: s.searchPlayers,
                prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.gold),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _results = []);
                        },
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),

            if (_searching)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator(color: AppTheme.gold)),
              ),

            if (_results.isNotEmpty) ...[
              ..._results.map((r) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.feltLight,
                        child: Text(r.user.avatar, style: const TextStyle(fontSize: 20)),
                      ),
                      title: Text(r.user.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${r.user.playerTag} • @${r.user.username}',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                      trailing: r.isFriend
                          ? const Icon(Icons.check_circle, color: Color(0xFF4ADE80))
                          : r.incomingRequestId != null
                              ? ElevatedButton(
                                  onPressed: () async {
                                    await socket.respondFriendRequest(r.incomingRequestId!, true);
                                    _search(_searchCtrl.text);
                                  },
                                  child: Text(s.accept, style: const TextStyle(fontSize: 12)),
                                )
                              : r.requestSent
                                  ? Chip(label: Text(s.requestSent, style: const TextStyle(fontSize: 11)))
                                  : ElevatedButton(
                                      onPressed: () async {
                                        final res = await socket.sendFriendRequest(r.user.id);
                                        if (res['ok'] == true) {
                                          _toast(s.requestSent);
                                          _search(_searchCtrl.text);
                                        }
                                      },
                                      child: Text(s.addFriend, style: const TextStyle(fontSize: 12)),
                                    ),
                    ),
                  )),
              const Divider(height: 22, color: Colors.white12),
            ],

            // Incoming friend requests
            if (socket.incomingRequests.isNotEmpty) ...[
              Text(
                '${s.friendRequests} (${socket.incomingRequests.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.goldSoft),
              ),
              const SizedBox(height: 8),
              ...socket.incomingRequests.map((req) {
                final u = req.from;
                if (u == null) return const SizedBox.shrink();
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.feltLight,
                      child: Text(u.avatar, style: const TextStyle(fontSize: 20)),
                    ),
                    title: Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(u.playerTag, style: const TextStyle(fontSize: 11, color: AppTheme.textMuted)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => socket.respondFriendRequest(req.id, true),
                          icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80)),
                          tooltip: s.accept,
                        ),
                        IconButton(
                          onPressed: () => socket.respondFriendRequest(req.id, false),
                          icon: const Icon(Icons.cancel_rounded, color: AppTheme.danger),
                          tooltip: s.decline,
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
            ],

            // Friends list
            Text(
              '${s.myFriends} (${socket.friends.length})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.goldSoft),
            ),
            const SizedBox(height: 8),

            if (socket.friends.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      const Icon(Icons.people_outline_rounded, size: 42, color: AppTheme.textMuted),
                      const SizedBox(height: 8),
                      Text(s.noFriendsYet, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textMuted)),
                    ],
                  ),
                ),
              )
            else
              ...socket.friends.map((f) {
                final dotColor = _statusColor(f.status);
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Stack(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppTheme.feltLight,
                          child: Text(f.user.avatar, style: const TextStyle(fontSize: 22)),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.cardSurface, width: 2),
                            ),
                          ),
                        ),
                      ],
                    ),
                    title: Text(f.user.displayName, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${_statusLabel(f.status, s)} • ${f.user.playerTag}',
                      style: TextStyle(fontSize: 11, color: dotColor),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => _openDM(f),
                          icon: const Icon(Icons.chat_bubble_outline_rounded, color: AppTheme.goldSoft, size: 20),
                          tooltip: s.chat,
                        ),
                        if (f.isOnline)
                          ElevatedButton(
                            onPressed: () => _inviteFriend(socket, f),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(s.invite, style: const TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _DirectChatSheet extends StatefulWidget {
  final FriendProfile friend;
  final AppStrings strings;

  const _DirectChatSheet({required this.friend, required this.strings});

  @override
  State<_DirectChatSheet> createState() => _DirectChatSheetState();
}

class _DirectChatSheetState extends State<_DirectChatSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send(SocketService socket) async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    await socket.sendDM(widget.friend.user.id, text);
  }

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<SocketService>();
    final myId = socket.currentUser?.id;
    final thread = socket.dmThreads[widget.friend.user.id] ?? [];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.58,
        padding: const EdgeInsets.all(14),
        decoration: const BoxDecoration(
          color: AppTheme.cardSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Row(
                children: [
                  Text(widget.friend.user.avatar, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Text(
                    widget.friend.user.displayName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.goldSoft),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 18),
              Expanded(
                child: ListView.builder(
                  itemCount: thread.length,
                  itemBuilder: (_, i) {
                    final m = thread[i];
                    final isMe = m.fromId == myId;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isMe ? AppTheme.feltLight : Colors.black38,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(m.text),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      onSubmitted: (_) => _send(socket),
                      decoration: InputDecoration(
                        hintText: widget.strings.typeMessage,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () => _send(socket),
                    style: IconButton.styleFrom(backgroundColor: AppTheme.gold, foregroundColor: AppTheme.feltDark),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
