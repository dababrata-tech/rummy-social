import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

import 'socket_service.dart';

class VoiceService extends ChangeNotifier {
  final SocketService socketService;
  StreamSubscription<Map<String, dynamic>>? _signalSub;

  MediaStream? _localStream;
  final Map<String, RTCPeerConnection> _peers = {};
  List<Map<String, dynamic>> _iceServers = const [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ];

  bool inCall = false;
  bool muted = false;
  bool speakerOn = true;
  String? error;

  VoiceService(this.socketService) {
    _signalSub = socketService.voiceSignalStream.stream.listen(_handleSignal);
  }

  Future<bool> joinCall() async {
    if (inCall) return true;
    error = null;

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      error = 'Microphone permission denied';
      notifyListeners();
      return false;
    }

    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });

      await Helper.setSpeakerphoneOn(speakerOn);

      final res = await socketService.emitWithAck('voice:join');
      if (res['ok'] != true) {
        error = res['error']?.toString() ?? 'Could not join call';
        await leaveCall();
        return false;
      }

      if (res['iceServers'] is List) {
        _iceServers = (res['iceServers'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }

      inCall = true;
      muted = false;
      notifyListeners();

      final existingPeers = (res['peers'] as List<dynamic>? ?? []).cast<String>();
      for (final peerId in existingPeers) {
        await _createOfferToPeer(peerId);
      }
      return true;
    } catch (e) {
      error = e.toString();
      await leaveCall();
      return false;
    }
  }

  Future<void> leaveCall() async {
    socketService.emitRaw('voice:leave');
    for (final pc in _peers.values) {
      await pc.close();
    }
    _peers.clear();

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        track.stop();
      }
      await _localStream!.dispose();
      _localStream = null;
    }

    inCall = false;
    muted = false;
    notifyListeners();
  }

  void toggleMute() {
    if (!inCall || _localStream == null) return;
    muted = !muted;
    for (final track in _localStream!.getAudioTracks()) {
      track.enabled = !muted;
    }
    socketService.emitRaw('voice:mute', {'muted': muted});
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    speakerOn = !speakerOn;
    await Helper.setSpeakerphoneOn(speakerOn);
    notifyListeners();
  }

  Future<RTCPeerConnection> _getOrCreatePeer(String peerId) async {
    final existing = _peers[peerId];
    if (existing != null) return existing;

    final config = {'iceServers': _iceServers, 'sdpSemantics': 'unified-plan'};
    final pc = await createPeerConnection(config);

    if (_localStream != null) {
      for (final track in _localStream!.getAudioTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }

    pc.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        socketService.emitRaw('voice:ice-candidate', {
          'to': peerId,
          'candidate': candidate.toMap(),
        });
      }
    };

    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateClosed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        _peers.remove(peerId);
      }
    };

    _peers[peerId] = pc;
    return pc;
  }

  Future<void> _createOfferToPeer(String peerId) async {
    final pc = await _getOrCreatePeer(peerId);
    final offer = await pc.createOffer({'offerToReceiveAudio': true});
    await pc.setLocalDescription(offer);
    socketService.emitRaw('voice:offer', {'to': peerId, 'sdp': offer.toMap()});
  }

  Future<void> _handleSignal(Map<String, dynamic> data) async {
    if (!inCall) return;
    final event = data['event'] as String?;

    try {
      if (event == 'voice:peer-left') {
        final peerId = data['peerId'] as String?;
        if (peerId != null && _peers.containsKey(peerId)) {
          await _peers[peerId]!.close();
          _peers.remove(peerId);
        }
        return;
      }

      if (event == 'voice:offer') {
        final from = data['from'] as String;
        final sdpMap = Map<String, dynamic>.from(data['sdp'] as Map);
        final pc = await _getOrCreatePeer(from);
        await pc.setRemoteDescription(
          RTCSessionDescription(sdpMap['sdp'] as String, sdpMap['type'] as String),
        );
        final answer = await pc.createAnswer({'offerToReceiveAudio': true});
        await pc.setLocalDescription(answer);
        socketService.emitRaw('voice:answer', {'to': from, 'sdp': answer.toMap()});
        return;
      }

      if (event == 'voice:answer') {
        final from = data['from'] as String;
        final sdpMap = Map<String, dynamic>.from(data['sdp'] as Map);
        final pc = _peers[from];
        if (pc != null) {
          await pc.setRemoteDescription(
            RTCSessionDescription(sdpMap['sdp'] as String, sdpMap['type'] as String),
          );
        }
        return;
      }

      if (event == 'voice:ice-candidate') {
        final from = data['from'] as String;
        final candMap = Map<String, dynamic>.from(data['candidate'] as Map);
        final pc = _peers[from];
        if (pc != null) {
          await pc.addCandidate(
            RTCIceCandidate(
              candMap['candidate'] as String?,
              candMap['sdpMid'] as String?,
              candMap['sdpMLineIndex'] as int?,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Voice signaling error: $e');
    }
  }

  @override
  void dispose() {
    _signalSub?.cancel();
    leaveCall();
    super.dispose();
  }
}
