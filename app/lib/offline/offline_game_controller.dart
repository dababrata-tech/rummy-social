import 'dart:async';
import 'package:flutter/foundation.dart';

import '../models/game_state.dart';
import '../models/player.dart';
import '../services/sound_service.dart';
import 'gin_rummy_engine.dart';
import 'hazari_engine.dart';
import 'indian_rummy_engine.dart';
import 'twenty_nine_engine.dart';

class OfflineGameController extends ChangeNotifier {
  static const String humanId = 'offline_human';

  final OfflineIndianRummyEngine _rummy = OfflineIndianRummyEngine();
  final OfflineGinRummyEngine _gin = OfflineGinRummyEngine();
  final OfflineHazariEngine _hazari = OfflineHazariEngine();
  final OfflineTwentyNineEngine _twentyNine = OfflineTwentyNineEngine();

  bool active = false;
  String? gameId;
  RoomState? room;
  GameViewState? game;
  Timer? _botTimer;
  SoundService? _sound;

  void attachSound(SoundService sound) => _sound = sound;

  void startOffline({
    required String selectedGameId,
    required String playerName,
    int botCount = 1,
  }) {
    _botTimer?.cancel();
    gameId = selectedGameId;
    active = true;

    final safeName = playerName.trim().isEmpty ? 'You' : playerName.trim();
    final actualBots = selectedGameId == 'gin_rummy'
        ? 1
        : (selectedGameId == 'hazari' || selectedGameId == 'twenty_nine')
            ? 3
            : botCount.clamp(1, 3);

    const botNames = ['Rahim 🤖', 'Sadia 🤖', 'Karim 🤖'];
    final players = <OfflinePlayerInfo>[
      OfflinePlayerInfo(id: humanId, name: safeName, isBot: false),
      for (var i = 0; i < actualBots; i++)
        OfflinePlayerInfo(id: 'bot_$i', name: botNames[i], isBot: true),
    ];

    if (selectedGameId == 'indian_rummy') {
      _rummy.startNewGame(players);
    } else if (selectedGameId == 'gin_rummy') {
      _gin.startNewGame(players);
    } else if (selectedGameId == 'hazari') {
      _hazari.startNewGame(players);
    } else {
      _twentyNine.startNewGame(players);
    }

    room = RoomState(
      code: 'OFFLINE',
      gameId: selectedGameId,
      hostId: humanId,
      status: 'playing',
      minPlayers: players.length,
      maxPlayers: players.length,
      players: players
          .map((p) => RoomPlayer(
                id: p.id,
                name: p.name,
                isHost: p.id == humanId,
                connected: true,
                inVoice: false,
                muted: false,
                speaking: false,
              ))
          .toList(),
      chat: const [],
    );

    _refreshView();
    _sound?.playDeal();
    _scheduleBotTurnIfNeeded();
  }

  Map<String, dynamic> sendAction(Map<String, dynamic> action) {
    if (!active || gameId == null) return {'ok': false, 'error': 'Offline game not active'};

    final prevPhase = game?.phase;
    Map<String, dynamic> res;
    if (gameId == 'indian_rummy') {
      res = _rummy.handleAction(humanId, action);
    } else if (gameId == 'gin_rummy') {
      res = _gin.handleAction(humanId, action);
    } else if (gameId == 'hazari') {
      res = _hazari.handleAction(humanId, action);
    } else {
      res = _twentyNine.handleAction(humanId, action);
    }

    if (res['ok'] == true && res['silent'] != true) {
      _refreshView();
      if ((game?.phase == 'round_over' || game?.phase == 'match_over') &&
          prevPhase != game?.phase) {
        _sound?.playWin();
      }
      _scheduleBotTurnIfNeeded();
    }
    return res;
  }

  void _refreshView() {
    if (gameId == 'indian_rummy') {
      game = _rummy.toClientView(humanId);
    } else if (gameId == 'gin_rummy') {
      game = _gin.toClientView(humanId);
    } else if (gameId == 'hazari') {
      game = _hazari.toClientView(humanId);
    } else {
      game = _twentyNine.toClientView(humanId);
    }
    notifyListeners();
  }

  bool get _isBotTurn {
    if (!active) return false;
    if (gameId == 'indian_rummy') return _rummy.isCurrentTurnBot;
    if (gameId == 'gin_rummy') return _gin.isCurrentTurnBot;
    if (gameId == 'twenty_nine') return _twentyNine.isCurrentTurnBot;
    return false;
  }

  void _scheduleBotTurnIfNeeded() {
    _botTimer?.cancel();
    if (!_isBotTurn) return;
    _botTimer = Timer(const Duration(milliseconds: 700), () {
      if (!_isBotTurn) return;
      final prevPhase = game?.phase;
      final prevTurn = game?.currentTurnPlayerId;
      if (gameId == 'indian_rummy') {
        _rummy.performBotStep();
      } else if (gameId == 'gin_rummy') {
        _gin.performBotStep();
      } else if (gameId == 'twenty_nine') {
        _twentyNine.performBotStep();
      }
      _refreshView();
      if ((game?.phase == 'round_over' || game?.phase == 'match_over') &&
          prevPhase != game?.phase) {
        _sound?.playWin();
      } else if (game?.currentTurnPlayerId == humanId && prevTurn != humanId) {
        _sound?.playTurn();
      } else {
        _sound?.playDiscard();
      }
      _scheduleBotTurnIfNeeded();
    });
  }

  void exitOffline() {
    _botTimer?.cancel();
    active = false;
    gameId = null;
    room = null;
    game = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _botTimer?.cancel();
    super.dispose();
  }
}
