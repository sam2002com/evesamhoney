import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// Half-duplex radio between vehicles, over the Ant Media server.
///
/// One shared stream id is the channel. Whoever holds the talk button publishes
/// to it; everyone else plays it. Ant Media permits a single publisher per
/// stream, and that is the feature rather than a limitation — it is exactly
/// what a walkie-talkie does, and a second guide pressing while someone is
/// talking is refused, which is what anyone who has used a radio expects.
///
/// Audio only. Video would be useless on a track and expensive on a park
/// connection.
enum WalkieState { idle, connecting, listening, talking, busy, failed }

class WalkieService {
  WebSocketChannel? _socket;
  RTCPeerConnection? _publisher;
  RTCPeerConnection? _player;
  MediaStream? _microphone;

  String _wsUrl = "";
  String _channel = "";

  final ValueNotifier<WalkieState> state =
      ValueNotifier<WalkieState>(WalkieState.idle);
  final ValueNotifier<String> lastError = ValueNotifier<String>("");

  static const Map<String, dynamic> _iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
    ]
  };

  bool get isConnected => _socket != null;

  /// Opens the channel and starts listening.
  Future<void> connect({
    required String wsUrl,
    required String channel,
  }) async {
    await disconnect();
    _wsUrl = wsUrl;
    _channel = channel;
    state.value = WalkieState.connecting;

    try {
      _socket = WebSocketChannel.connect(Uri.parse(_wsUrl));
      _socket!.stream.listen(
        _onMessage,
        onError: (_) => _fail("Radio connection lost"),
        onDone: () {
          if (state.value != WalkieState.idle) _fail("Radio connection closed");
        },
      );
      await _startPlaying();
    } catch (_) {
      _fail("Could not reach the radio");
    }
  }

  Future<void> disconnect() async {
    await _stopTalking();
    await _player?.close();
    _player = null;
    await _socket?.sink.close();
    _socket = null;
    state.value = WalkieState.idle;
  }

  void _send(Map<String, dynamic> message) {
    try {
      _socket?.sink.add(jsonEncode(message));
    } catch (_) {
      _fail("Radio connection lost");
    }
  }

  void _fail(String reason) {
    lastError.value = reason;
    state.value = WalkieState.failed;
  }

  // ---------------------------------------------------------------- listening

  Future<void> _startPlaying() async {
    _player = await createPeerConnection(_iceServers);
    _player!.onIceCandidate = (c) => _send({
          "command": "takeCandidate",
          "streamId": _channel,
          "label": c.sdpMLineIndex,
          "id": c.sdpMid,
          "candidate": c.candidate,
        });
    // The far end's audio plays through the device's normal output, which is
    // whatever the sound-channels screen has selected.
    _player!.onTrack = (_) {};

    _send({"command": "play", "streamId": _channel});
    state.value = WalkieState.listening;
  }

  // ------------------------------------------------------------------ talking

  /// Press. Fails quietly to [WalkieState.busy] when somebody else holds the
  /// channel — the guide hears nothing and sees "someone is talking", which is
  /// the same information a radio gives by staying silent.
  Future<void> startTalking() async {
    if (state.value == WalkieState.talking || _socket == null) return;

    try {
      _microphone = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': false,
      });

      _publisher = await createPeerConnection(_iceServers);
      for (final track in _microphone!.getAudioTracks()) {
        await _publisher!.addTrack(track, _microphone!);
      }
      _publisher!.onIceCandidate = (c) => _send({
            "command": "takeCandidate",
            "streamId": _channel,
            "label": c.sdpMLineIndex,
            "id": c.sdpMid,
            "candidate": c.candidate,
          });

      _send({
        "command": "publish",
        "streamId": _channel,
        "token": "",
        "video": false,
        "audio": true,
      });
      state.value = WalkieState.talking;
    } catch (_) {
      await _stopTalking();
      _fail("Could not open the microphone");
    }
  }

  /// Release. The channel is handed back immediately so the next guide can
  /// press — holding it a moment longer is how radios end up deadlocked.
  Future<void> stopTalking() async {
    if (state.value != WalkieState.talking) return;
    _send({"command": "stop", "streamId": _channel});
    await _stopTalking();
    state.value = WalkieState.listening;
  }

  Future<void> _stopTalking() async {
    for (final track in _microphone?.getTracks() ?? <MediaStreamTrack>[]) {
      await track.stop();
    }
    await _microphone?.dispose();
    _microphone = null;
    await _publisher?.close();
    _publisher = null;
  }

  // ---------------------------------------------------------------- signalling

  Future<void> _onMessage(dynamic raw) async {
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode("$raw") as Map<String, dynamic>;
    } catch (_) {
      return;
    }

    switch ("${msg["command"]}") {
      case "start":
        // Ant Media is ready for our offer.
        final pc = _publisher;
        if (pc == null) return;
        final offer = await pc.createOffer({
          'offerToReceiveAudio': false,
          'offerToReceiveVideo': false,
        });
        await pc.setLocalDescription(offer);
        _send({
          "command": "takeConfiguration",
          "streamId": _channel,
          "type": "offer",
          "sdp": offer.sdp,
        });
        break;

      case "takeConfiguration":
        final type = "${msg["type"]}";
        final sdp = "${msg["sdp"]}";
        final pc = type == "offer" ? _player : _publisher;
        if (pc == null) return;
        await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
        if (type == "offer") {
          final answer = await pc.createAnswer();
          await pc.setLocalDescription(answer);
          _send({
            "command": "takeConfiguration",
            "streamId": _channel,
            "type": "answer",
            "sdp": answer.sdp,
          });
        }
        break;

      case "takeCandidate":
        final pc = _publisher ?? _player;
        if (pc == null) return;
        await pc.addCandidate(RTCIceCandidate(
          "${msg["candidate"]}",
          "${msg["id"]}",
          msg["label"] is int ? msg["label"] as int : 0,
        ));
        break;

      case "error":
        final definition = "${msg["definition"]}";
        // Somebody already holds the channel. Not a fault — it is a radio.
        if (definition.contains("streamIdInUse") ||
            definition.contains("already publishing")) {
          await _stopTalking();
          state.value = WalkieState.busy;
          lastError.value = "Someone else is talking";
        } else if (definition.contains("no_stream_exist")) {
          // Nobody is on air yet; keep listening rather than reporting a fault.
          state.value = WalkieState.listening;
        } else {
          _fail(definition.isEmpty ? "Radio error" : definition);
        }
        break;
    }
  }

  void dispose() {
    disconnect();
    state.dispose();
    lastError.dispose();
  }
}
