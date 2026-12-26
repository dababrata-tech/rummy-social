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
  final Map<String, MediaStream> _remoteStreams = {};
  final Map<String, List<RTCIceCandidate>> _pendingCandidates = {};
  final Set<String> _remoteDescriptionSet = {};

  List<Map<String, dynamic>> _iceServers = const [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ];

  Timer? _speakingTimer;
  bool _lastSpeaking = false;

  bool inCall = false;
  bool connecting = false;
  bool muted = false;
  bool speakerOn = true;
  bool turnEnabled = false;
  String? error;
  String callStatus = 'idle'; // idle | waiting | connecting | connected | error
  String lastDiag = '';

  VoiceService(this.socketService) {
    _signalSub = socketService.voiceSignalStream.stream.listen(_handleSignal);
  }

  int get connectedPeerCount => _remoteStreams.length;

  void _setDiag(String msg) {
    lastDiag = msg;
    debugPrint('[Voice] $msg');
    notifyListeners();
  }

  Future<bool> joinCall() async {
    if (inCall || connecting) return inCall;
    error = null;
    connecting = true;
    callStatus = 'connecting';
    _setDiag('Requesting mic permission...');

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      connecting = false;
      callStatus = 'error';
      error = 'Microphone permission denied';
      _setDiag(error!);
      return false;
    }

    try {
      await Permission.bluetoothConnect.request();
    } catch (_) {}

    // Best-effort Android communication audio setup (never abort call if OEM rejects)
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await Helper.setAndroidAudioConfiguration(
          AndroidAudioConfiguration(
            manageAudioFocus: true,
            androidAudioMode: AndroidAudioMode.inCommunication,
            androidAudioFocusMode: AndroidAudioFocusMode.gain,
            androidAudioStreamType: AndroidAudioStreamType.voiceCall,
            androidAudioAttributesUsageType: AndroidAudioAttributesUsageType.voiceCommunication,
            androidAudioAttributesContentType: AndroidAudioAttributesContentType.speech,
          ),
        );
      } catch (e) {
        _setDiag('AudioConfig skipped: $e');
      }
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

      final res = await socketService.emitWithAck('voice:join');
      if (res['ok'] != true) {
        error = res['error']?.toString() ?? 'Could not join call';
        await leaveCall(setError: error);
        return false;
      }

      if (res['iceServers'] is List) {
        _iceServers = (res['iceServers'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      turnEnabled = res['turnEnabled'] == true;

      inCall = true;
      connecting = false;
      muted = false;
      callStatus = 'waiting';

      try {
        await Helper.setSpeakerphoneOn(speakerOn);
      } catch (_) {}
      _startSpeakingMonitor();

      final existingPeers = (res['peers'] as List<dynamic>? ?? []).cast<String>();
      _setDiag('Joined voice (${existingPeers.length} peer(s), TURN=$turnEnabled)');
      for (final peerId in existingPeers) {
        await _createOfferToPeer(peerId);
      }
      notifyListeners();
      return true;
    } catch (e) {
      await leaveCall(setError: e.toString());
      return false;
    }
  }

  Future<void> rejoinAfterReconnect() async {
    if (!inCall) return;
    for (final pc in _peers.values) {
      try {
        await pc.close();
      } catch (_) {}
    }
    _peers.clear();
    _remoteStreams.clear();
    _pendingCandidates.clear();
    _remoteDescriptionSet.clear();

    final res = await socketService.emitWithAck('voice:join');
    if (res['ok'] == true) {
      if (res['iceServers'] is List) {
        _iceServers = (res['iceServers'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
      turnEnabled = res['turnEnabled'] == true;
      final existingPeers = (res['peers'] as List<dynamic>? ?? []).cast<String>();
      callStatus = existingPeers.isEmpty ? 'waiting' : 'connecting';
      for (final peerId in existingPeers) {
        await _createOfferToPeer(peerId);
      }
      notifyListeners();
    }
  }

  Future<void> leaveCall({String? setError}) async {
    _speakingTimer?.cancel();
    _speakingTimer = null;
    _lastSpeaking = false;

    if (inCall) {
      socketService.emitRaw('voice:leave');
    }
    for (final pc in _peers.values) {
      try {
        await pc.close();
      } catch (_) {}
    }
    _peers.clear();
    _remoteStreams.clear();
    _pendingCandidates.clear();
    _remoteDescriptionSet.clear();

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        track.stop();
      }
      await _localStream!.dispose();
      _localStream = null;
    }

    inCall = false;
    connecting = false;
    muted = false;
    error = setError;
    callStatus = setError != null ? 'error' : 'idle';
    if (setError != null) _setDiag('Error: $setError');
    notifyListeners();
  }

  void toggleMute() {
    if (!inCall || _localStream == null) return;
    muted = !muted;
    for (final track in _localStream!.getAudioTracks()) {
      track.enabled = !muted;
    }
    if (muted && _lastSpeaking) {
      _lastSpeaking = false;
      socketService.emitRaw('voice:speaking', {'speaking': false});
    }
    socketService.emitRaw('voice:mute', {'muted': muted});
    notifyListeners();
  }

  Future<void> toggleSpeaker() async {
    speakerOn = !speakerOn;
    try {
      await Helper.setSpeakerphoneOn(speakerOn);
    } catch (_) {}
    notifyListeners();
  }

  void _startSpeakingMonitor() {
    _speakingTimer?.cancel();
    _speakingTimer = Timer.periodic(const Duration(milliseconds: 450), (_) async {
      if (!inCall || muted || _peers.isEmpty) {
        if (_lastSpeaking) {
          _lastSpeaking = false;
          socketService.emitRaw('voice:speaking', {'speaking': false});
        }
        return;
      }
      try {
        final pc = _peers.values.first;
        final reports = await pc.getStats();
        bool speaking = false;
        for (final r in reports) {
          if (r.type == 'media-source' || r.values['kind'] == 'audio') {
            final level = r.values['audioLevel'];
            if (level is num && level > 0.04) {
              speaking = true;
              break;
            }
          }
        }
        if (speaking != _lastSpeaking) {
          _lastSpeaking = speaking;
          socketService.emitRaw('voice:speaking', {'speaking': speaking});
        }
      } catch (_) {}
    });
  }

  Future<RTCPeerConnection> _getOrCreatePeer(String peerId) async {
    final existing = _peers[peerId];
    if (existing != null) return existing;

    final config = <String, dynamic>{
      'iceServers': _iceServers,
      'sdpSemantics': 'unified-plan',
      'iceTransportPolicy': 'all',
      'rtcpMuxPolicy': 'require',
    };
    final pc = await createPeerConnection(config);

    if (_localStream != null) {
      for (final track in _localStream!.getAudioTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }

    pc.onTrack = (RTCTrackEvent event) {
      if (event.track.kind == 'audio') {
        event.track.enabled = true;
        if (event.streams.isNotEmpty) {
          _remoteStreams[peerId] = event.streams.first;
        }
        callStatus = 'connected';
        error = null;
        try {
          Helper.setSpeakerphoneOn(speakerOn);
        } catch (_) {}
        _setDiag('Audio track received from $peerId');
      }
    };

    pc.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        socketService.emitRaw('voice:ice-candidate', {
          'to': peerId,
          'candidate': {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          },
        });
      }
    };

    pc.onIceConnectionState = (state) {
      _setDiag('ICE($peerId): ${state.name}');
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        callStatus = 'connected';
        error = null;
        try {
          Helper.setSpeakerphoneOn(speakerOn);
        } catch (_) {}
        notifyListeners();
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        // One automatic ICE restart attempt before showing error
        pc.restartIce();
        error = turnEnabled
            ? 'Voice reconnecting...'
            : 'Router/AP isolation or mobile NAT blocked P2P (TURN recommended)';
        callStatus = 'error';
        notifyListeners();
      }
    };

    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        callStatus = 'connected';
        error = null;
        notifyListeners();
      } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        _removePeer(peerId);
      }
    };

    _peers[peerId] = pc;
    return pc;
  }

  Future<void> _drainPendingCandidates(String peerId, RTCPeerConnection pc) async {
    final queue = _pendingCandidates.remove(peerId);
    if (queue == null || queue.isEmpty) return;
    for (final c in queue) {
      try {
        await pc.addCandidate(c);
      } catch (e) {
        debugPrint('Queued ICE add error: $e');
      }
    }
  }

  Future<void> _removePeer(String peerId) async {
    _pendingCandidates.remove(peerId);
    _remoteDescriptionSet.remove(peerId);
    _remoteStreams.remove(peerId);
    final pc = _peers.remove(peerId);
    if (pc != null) {
      try {
        await pc.close();
      } catch (_) {}
    }
    if (inCall && _peers.isEmpty) {
      callStatus = 'waiting';
    }
    notifyListeners();
  }

  Future<void> _createOfferToPeer(String peerId) async {
    _setDiag('Sending offer to $peerId');
    final pc = await _getOrCreatePeer(peerId);
    final offer = await pc.createOffer({'offerToReceiveAudio': true});
    await pc.setLocalDescription(offer);
    socketService.emitRaw('voice:offer', {
      'to': peerId,
      'sdp': {'sdp': offer.sdp, 'type': offer.type},
    });
  }

  Future<void> _handleSignal(Map<String, dynamic> data) async {
    if (!inCall) return;
    final event = data['event'] as String?;

    try {
      if (event == 'voice:peer-joined') {
        final peerId = data['peerId'] as String?;
        if (peerId != null && !_peers.containsKey(peerId)) {
          _setDiag('Peer joined: $peerId (waiting for offer)');
        }
        return;
      }

      if (event == 'voice:peer-left') {
        final peerId = data['peerId'] as String?;
        if (peerId != null) await _removePeer(peerId);
        return;
      }

      if (event == 'voice:offer') {
        final from = data['from'] as String;
        final sdpMap = Map<String, dynamic>.from(data['sdp'] as Map);
        _setDiag('Offer received from $from');
        // Clean stale peer if re-offering
        if (_peers.containsKey(from)) {
          await _removePeer(from);
        }
        final pc = await _getOrCreatePeer(from);
        await pc.setRemoteDescription(
          RTCSessionDescription(sdpMap['sdp'] as String, sdpMap['type'] as String),
        );
        _remoteDescriptionSet.add(from);
        await _drainPendingCandidates(from, pc);

        final answer = await pc.createAnswer({'offerToReceiveAudio': true});
        await pc.setLocalDescription(answer);
        socketService.emitRaw('voice:answer', {
          'to': from,
          'sdp': {'sdp': answer.sdp, 'type': answer.type},
        });
        callStatus = 'connecting';
        notifyListeners();
        return;
      }

      if (event == 'voice:answer') {
        final from = data['from'] as String;
        final sdpMap = Map<String, dynamic>.from(data['sdp'] as Map);
        final pc = _peers[from];
        if (pc != null) {
          _setDiag('Answer received from $from');
          await pc.setRemoteDescription(
            RTCSessionDescription(sdpMap['sdp'] as String, sdpMap['type'] as String),
          );
          _remoteDescriptionSet.add(from);
          await _drainPendingCandidates(from, pc);
        }
        return;
      }

      if (event == 'voice:ice-candidate') {
        final from = data['from'] as String;
        final candMap = Map<String, dynamic>.from(data['candidate'] as Map);
        final rawIdx = candMap['sdpMLineIndex'];
        final sdpMLineIndex = rawIdx is int ? rawIdx : (rawIdx is num ? rawIdx.toInt() : 0);
        final candidate = RTCIceCandidate(
          candMap['candidate']?.toString(),
          candMap['sdpMid']?.toString(),
          sdpMLineIndex,
        );
        final pc = _peers[from];
        if (pc == null || !_remoteDescriptionSet.contains(from)) {
          _pendingCandidates.putIfAbsent(from, () => []).add(candidate);
          return;
        }
        await pc.addCandidate(candidate);
      }
    } catch (e) {
      error = e.toString();
      callStatus = 'error';
      _setDiag('Signal error ($event): $e');
    }
  }

  @override
  void dispose() {
    _signalSub?.cancel();
    _speakingTimer?.cancel();
    leaveCall();
    super.dispose();
  }
}
