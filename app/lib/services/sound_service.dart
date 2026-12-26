import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SoundService extends ChangeNotifier {
  static const _prefKey = 'rummy_sound_enabled';
  final AudioPlayer _player = AudioPlayer();
  bool enabled = true;

  SoundService() {
    _configureAudioContext();
    _load();
    _player.setReleaseMode(ReleaseMode.stop);
  }

  Future<void> _configureAudioContext() async {
    try {
      // Never steal Android AudioFocus from WebRTC voice calls!
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: false,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );
    } catch (e) {
      debugPrint('AudioContext config error: $e');
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    enabled = prefs.getBool(_prefKey) ?? true;
    notifyListeners();
  }

  Future<void> toggle() async {
    enabled = !enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    notifyListeners();
    if (enabled) playTap();
  }

  Future<void> _play(String file, {double volume = 0.7}) async {
    if (!enabled) return;
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/$file'), volume: volume);
    } catch (e) {
      debugPrint('Sound play error ($file): $e');
    }
  }

  void playTap() => _play('tap.wav', volume: 0.45);
  void playDraw() => _play('draw.wav', volume: 0.65);
  void playDiscard() => _play('discard.wav', volume: 0.75);
  void playDeal() => _play('deal.wav', volume: 0.75);
  void playWin() => _play('win.wav', volume: 0.85);
  void playChat() => _play('chat.wav', volume: 0.55);
  void playInvite() => _play('invite.wav', volume: 0.85);
  void playTurn() => _play('turn.wav', volume: 0.85);
  void playError() => _play('error.wav', volume: 0.65);

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }
}
