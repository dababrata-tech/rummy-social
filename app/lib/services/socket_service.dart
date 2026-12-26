import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';
import '../models/chat_message.dart';
import '../models/game_state.dart';
import '../models/user_profile.dart';
import 'platform_service.dart';

class SocketService extends ChangeNotifier {
  static const _prefServerUrl = 'rummy_server_url';
  static const _prefToken = 'rummy_auth_token';

  io.Socket? _socket;
  bool initialized = false;
  bool connected = false;
  bool searchingQuickMatch = false;
  bool turnEnabled = false;
  int unreadChatCount = 0;
  bool _wasInRoom = false;

  String serverUrl = AppConfig.defaultServerUrl;
  String? authToken;
  UserProfile? currentUser;

  List<FriendProfile> friends = [];
  List<FriendRequestItem> incomingRequests = [];
  List<FriendRequestItem> outgoingRequests = [];
  GameInvite? pendingInvite;
  final Map<String, List<DirectMessageItem>> dmThreads = {};

  RoomState? room;
  GameViewState? game;
  String? lastError;

  final List<ChatMessage> messages = [];
  final StreamController<EmojiBurst> emojiStream = StreamController.broadcast();
  final StreamController<ChatMessage> chatMessageStream = StreamController.broadcast();
  final StreamController<void> reconnectedStream = StreamController.broadcast();
  final StreamController<String> soundEventStream = StreamController.broadcast();
  final StreamController<Map<String, dynamic>> voiceSignalStream = StreamController.broadcast();

  String? get myId => currentUser?.id ?? _socket?.id;
  bool get isLoggedIn => currentUser != null && authToken != null;
  int get onlineFriendsCount => friends.where((f) => f.isOnline).length;

  void clearUnreadChat() {
    if (unreadChatCount == 0) return;
    unreadChatCount = 0;
    notifyListeners();
  }

  Future<void> refreshServerHealth() async {
    try {
      final res = await http
          .get(Uri.parse('$serverUrl/health'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        turnEnabled = data['turnEnabled'] == true;
        notifyListeners();
      }
    } catch (_) {}
  }

  void _syncKeepAlive() {
    final active = room != null;
    if (active && !_wasInRoom) {
      _wasInRoom = true;
      PlatformService.startKeepAlive(
        title: 'রামি — ${room!.code}',
        text: 'খেলা ও ভয়েস কল চালু আছে',
      );
    } else if (!active && _wasInRoom) {
      _wasInRoom = false;
      PlatformService.stopKeepAlive();
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_prefServerUrl);
    if (savedUrl == null ||
        savedUrl.isEmpty ||
        (savedUrl.contains('10.0.2.2') && AppConfig.defaultServerUrl.startsWith('https://'))) {
      serverUrl = AppConfig.defaultServerUrl;
      await prefs.setString(_prefServerUrl, serverUrl);
    } else {
      serverUrl = savedUrl;
    }
    authToken = prefs.getString(_prefToken);

    if (authToken != null && authToken!.isNotEmpty) {
      await _restoreSession();
    }
    refreshServerHealth();
    initialized = true;
    notifyListeners();
  }

  Future<void> setServerUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/$'), '');
    if (cleaned.isEmpty) return;
    serverUrl = cleaned;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefServerUrl, serverUrl);
    if (isLoggedIn) {
      connect(serverUrl);
    }
    notifyListeners();
  }

  Future<void> _restoreSession() async {
    try {
      final res = await http
          .get(
            Uri.parse('$serverUrl/auth/me'),
            headers: {'Authorization': 'Bearer $authToken'},
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        currentUser = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
        connect(serverUrl);
      } else {
        authToken = null;
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefToken);
      }
    } catch (e) {
      lastError = e.toString();
    }
  }

  Future<Map<String, dynamic>> register({
    required String username,
    required String password,
    required String displayName,
    required String avatar,
  }) async {
    return _authPost('/auth/register', {
      'username': username.trim(),
      'password': password,
      'displayName': displayName.trim(),
      'avatar': avatar,
    });
  }

  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    return _authPost('/auth/login', {
      'username': username.trim(),
      'password': password,
    });
  }

  Future<Map<String, dynamic>> _authPost(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(
            Uri.parse('$serverUrl$path'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 8));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300 && data['ok'] == true) {
        authToken = data['token'] as String;
        currentUser = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_prefToken, authToken!);
        lastError = null;
        connect(serverUrl);
        notifyListeners();
        return {'ok': true};
      }
      return {'ok': false, 'error': data['error']?.toString() ?? 'Request failed'};
    } catch (e) {
      return {'ok': false, 'error': 'Server unreachable: $serverUrl'};
    }
  }

  Future<Map<String, dynamic>> updateProfile({String? displayName, String? avatar}) async {
    if (authToken == null) return {'ok': false, 'error': 'Not logged in'};
    try {
      final res = await http
          .patch(
            Uri.parse('$serverUrl/profile'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $authToken',
            },
            body: jsonEncode({
              if (displayName != null) 'displayName': displayName.trim(),
              if (avatar != null) 'avatar': avatar,
            }),
          )
          .timeout(const Duration(seconds: 6));
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && data['ok'] == true) {
        currentUser = UserProfile.fromJson(Map<String, dynamic>.from(data['user'] as Map));
        notifyListeners();
        return {'ok': true};
      }
      return {'ok': false, 'error': data['error']?.toString() ?? 'Update failed'};
    } catch (e) {
      return {'ok': false, 'error': e.toString()};
    }
  }

  Future<void> logout() async {
    if (room != null) {
      await leaveRoom();
    }
    disconnect();
    authToken = null;
    currentUser = null;
    friends = [];
    incomingRequests = [];
    outgoingRequests = [];
    pendingInvite = null;
    dmThreads.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefToken);
    notifyListeners();
  }

  void connect(String url) {
    final trimmed = url.trim().replaceAll(RegExp(r'/$'), '');
    if (_socket != null && serverUrl == trimmed && connected) return;

    disconnect();
    serverUrl = trimmed;

    _socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': authToken ?? ''})
          .disableAutoConnect()
          .enableReconnection()
          .build(),
    );

    _socket!.onConnect((_) {
      connected = true;
      lastError = null;
      if (authToken != null) {
        _socket!.emitWithAck('auth:attach', {'token': authToken}, ack: (resp) {
          if (resp is Map && resp['reconnected'] == true) {
            reconnectedStream.add(null);
          }
        });
        emitRaw('social:sync');
      }
      refreshServerHealth();
      notifyListeners();
    });

    _socket!.onDisconnect((_) {
      connected = false;
      notifyListeners();
    });

    _socket!.onConnectError((err) {
      connected = false;
      lastError = err.toString();
      notifyListeners();
    });

    _socket!.on('profile:updated', (data) {
      final map = Map<String, dynamic>.from(data as Map);
      if (map['user'] is Map) {
        currentUser = UserProfile.fromJson(Map<String, dynamic>.from(map['user'] as Map));
        notifyListeners();
      }
    });

    _socket!.on('social:updated', (data) {
      final map = Map<String, dynamic>.from(data as Map);
      final rawFriends = (map['friends'] as List<dynamic>? ?? []);
      friends = rawFriends
          .map((e) => FriendProfile.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final reqs = Map<String, dynamic>.from(map['requests'] as Map? ?? {});
      incomingRequests = (reqs['incoming'] as List<dynamic>? ?? [])
          .map((e) => FriendRequestItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      outgoingRequests = (reqs['outgoing'] as List<dynamic>? ?? [])
          .map((e) => FriendRequestItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifyListeners();
    });

    _socket!.on('social:invited', (data) {
      pendingInvite = GameInvite.fromJson(Map<String, dynamic>.from(data as Map));
      soundEventStream.add('invite');
      notifyListeners();
    });

    _socket!.on('dm:message', (data) {
      final msg = DirectMessageItem.fromJson(Map<String, dynamic>.from(data as Map));
      final myUid = currentUser?.id;
      final peerId = msg.fromId == myUid ? msg.toId : msg.fromId;
      dmThreads.putIfAbsent(peerId, () => []);
      if (!dmThreads[peerId]!.any((m) => m.id == msg.id)) {
        dmThreads[peerId]!.add(msg);
      }
      notifyListeners();
    });

    _socket!.on('room:updated', (data) {
      final map = Map<String, dynamic>.from(data as Map);
      room = RoomState.fromJson(map);
      messages
        ..clear()
        ..addAll(room!.chat);
      searchingQuickMatch = false;
      _syncKeepAlive();
      notifyListeners();
    });

    _socket!.on('match:found', (data) {
      room = RoomState.fromJson(Map<String, dynamic>.from(data as Map));
      searchingQuickMatch = false;
      soundEventStream.add('invite');
      _syncKeepAlive();
      notifyListeners();
    });

    _socket!.on('game:state', (data) {
      final prevPhase = game?.phase;
      final prevTurn = game?.currentTurnPlayerId;
      game = GameViewState.fromJson(Map<String, dynamic>.from(data as Map));
      if (prevPhase == null || prevPhase == 'waiting') {
        soundEventStream.add('deal');
      } else if ((game!.phase == 'round_over' || game!.phase == 'match_over') &&
          prevPhase != game!.phase) {
        soundEventStream.add('win');
      } else if (game!.currentTurnPlayerId == myId && prevTurn != myId) {
        soundEventStream.add('turn');
      }
      notifyListeners();
    });

    _socket!.on('chat:message', (data) {
      final msg = ChatMessage.fromJson(Map<String, dynamic>.from(data as Map));
      messages.add(msg);
      if (msg.senderId != myId) {
        unreadChatCount += 1;
        soundEventStream.add('chat');
      }
      chatMessageStream.add(msg);
      notifyListeners();
    });

    _socket!.on('emoji:burst', (data) {
      final map = Map<String, dynamic>.from(data as Map);
      emojiStream.add(
        EmojiBurst(
          id: '${map['timestamp']}_${map['senderId']}',
          senderName: map['senderName'] as String? ?? 'Player',
          emoji: map['emoji'] as String? ?? '🔥',
        ),
      );
    });

    _socket!.on('voice:speaking-updated', (data) {
      if (room == null) return;
      final map = Map<String, dynamic>.from(data as Map);
      final peerId = map['peerId'] as String?;
      final speaking = map['speaking'] == true;
      final updated = room!.players
          .map((p) => p.id == peerId ? p.copyWith(speaking: speaking) : p)
          .toList();
      room = RoomState(
        code: room!.code,
        gameId: room!.gameId,
        hostId: room!.hostId,
        status: room!.status,
        minPlayers: room!.minPlayers,
        maxPlayers: room!.maxPlayers,
        players: updated,
        chat: room!.chat,
      );
      notifyListeners();
    });

    for (final evt in [
      'voice:peer-joined',
      'voice:peer-left',
      'voice:offer',
      'voice:answer',
      'voice:ice-candidate',
    ]) {
      _socket!.on(evt, (data) {
        final map = Map<String, dynamic>.from(data as Map);
        map['event'] = evt;
        voiceSignalStream.add(map);
      });
    }

    _socket!.connect();
  }

  Future<Map<String, dynamic>> emitWithAck(String event, [Map<String, dynamic>? payload]) async {
    final socket = _socket;
    if (socket == null || !connected) {
      return {'ok': false, 'error': 'Not connected to server'};
    }
    final completer = Completer<Map<String, dynamic>>();
    socket.emitWithAck(event, payload ?? {}, ack: (response) {
      if (response is Map) {
        completer.complete(Map<String, dynamic>.from(response));
      } else {
        completer.complete({'ok': true});
      }
    });
    return completer.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () => {'ok': false, 'error': 'Server timeout'},
    );
  }

  void emitRaw(String event, [Map<String, dynamic>? payload]) {
    _socket?.emit(event, payload ?? {});
  }

  // Social helpers
  void syncFriends() => emitRaw('social:sync');

  Future<Map<String, List<FriendProfile>>> fetchOnlinePlayers() async {
    final res = await emitWithAck('social:online-players');
    if (res['ok'] != true) return {'friends': [], 'others': []};
    final f = (res['friends'] as List<dynamic>? ?? [])
        .map((e) => FriendProfile.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final o = (res['others'] as List<dynamic>? ?? [])
        .map((e) => FriendProfile.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return {'friends': f, 'others': o};
  }

  Future<List<SearchUserResult>> searchUsers(String query) async {
    final res = await emitWithAck('social:search', {'query': query});
    if (res['ok'] != true) return [];
    return (res['results'] as List<dynamic>? ?? [])
        .map((e) => SearchUserResult.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<Map<String, dynamic>> sendFriendRequest(String toUserId) {
    return emitWithAck('social:request', {'toUserId': toUserId});
  }

  Future<Map<String, dynamic>> respondFriendRequest(String requestId, bool accept) {
    return emitWithAck('social:respond', {'requestId': requestId, 'accept': accept});
  }

  Future<Map<String, dynamic>> removeFriend(String friendId) {
    return emitWithAck('social:remove', {'friendId': friendId});
  }

  Future<Map<String, dynamic>> inviteFriend(String friendId, {String? roomCode}) {
    return emitWithAck('social:invite', {
      'friendId': friendId,
      if (roomCode != null) 'roomCode': roomCode,
    });
  }

  void dismissInvite() {
    pendingInvite = null;
    notifyListeners();
  }

  Future<void> acceptInvite(GameInvite invite) async {
    pendingInvite = null;
    notifyListeners();
    await joinRoom(code: invite.roomCode, name: currentUser?.displayName ?? 'Player');
  }

  Future<void> loadDMHistory(String friendId) async {
    final res = await emitWithAck('dm:history', {'friendId': friendId});
    if (res['ok'] == true) {
      dmThreads[friendId] = (res['messages'] as List<dynamic>? ?? [])
          .map((e) => DirectMessageItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> sendDM(String toUserId, String text) {
    return emitWithAck('dm:send', {'toUserId': toUserId, 'text': text});
  }

  // Room & Game helpers
  Future<Map<String, dynamic>> createRoom({required String gameId, String? name}) {
    return emitWithAck('room:create', {
      'gameId': gameId,
      'name': name ?? currentUser?.displayName ?? 'Player',
    });
  }

  Future<Map<String, dynamic>> joinRoom({required String code, String? name}) {
    return emitWithAck('room:join', {
      'code': code,
      'name': name ?? currentUser?.displayName ?? 'Player',
    });
  }

  Future<Map<String, dynamic>> quickMatch({required String gameId, String? name}) async {
    searchingQuickMatch = true;
    notifyListeners();
    final res = await emitWithAck('match:quick', {
      'gameId': gameId,
      'name': name ?? currentUser?.displayName ?? 'Player',
    });
    if (res['ok'] != true || res['matched'] == true) {
      searchingQuickMatch = false;
      notifyListeners();
    }
    return res;
  }

  void cancelQuickMatch() {
    searchingQuickMatch = false;
    emitRaw('match:cancel');
    notifyListeners();
  }

  Future<Map<String, dynamic>> startGame() => emitWithAck('game:start');

  Future<Map<String, dynamic>> sendGameAction(Map<String, dynamic> action) {
    return emitWithAck('game:action', action);
  }

  /// Fire-and-forget silent sync of Indian Rummy arranged groups (works off-turn).
  void syncRummyGroups(List<List<String>> groups) {
    emitRaw('game:action', {
      'type': 'sync_groups',
      'groups': groups,
    });
  }

  void sendChat(String text, {bool isQuickChat = false}) {
    if (text.trim().isEmpty) return;
    emitRaw('chat:send', {'text': text.trim(), 'isQuickChat': isQuickChat});
  }

  void sendEmoji(String emoji) {
    emitRaw('emoji:send', {'emoji': emoji});
  }

  Future<void> leaveRoom() async {
    await emitWithAck('room:leave');
    room = null;
    game = null;
    unreadChatCount = 0;
    messages.clear();
    _syncKeepAlive();
    notifyListeners();
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    connected = false;
  }

  @override
  void dispose() {
    disconnect();
    emojiStream.close();
    chatMessageStream.close();
    reconnectedStream.close();
    soundEventStream.close();
    voiceSignalStream.close();
    super.dispose();
  }
}
