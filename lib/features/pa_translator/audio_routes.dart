import 'package:flutter/services.dart';

/// One audio device the phone can use for voice.
class AudioRoute {
  final int id;
  final String name;
  final String type;
  final bool selected;

  AudioRoute({
    required this.id,
    required this.name,
    required this.type,
    required this.selected,
  });

  /// Devices report a blank product name surprisingly often, so fall back to
  /// something a guide can recognise in a list.
  String get label {
    if (name.trim().isNotEmpty) return name.trim();
    switch (type) {
      case 'speaker':
        return 'Phone loudspeaker';
      case 'earpiece':
        return 'Phone earpiece';
      case 'wired_headset':
        return 'Wired headset';
      case 'wired_headphones':
        return 'Wired headphones';
      case 'bluetooth':
      case 'bluetooth_le':
        return 'Bluetooth device';
      case 'usb':
        return 'USB audio';
      default:
        return 'Audio device';
    }
  }

  bool get isBluetooth => type == 'bluetooth' || type == 'bluetooth_le';
  bool get isSpeaker => type == 'speaker';
}

/// Chooses which device carries the guide's voice and the van's announcements.
///
/// Backed by AudioManager.setCommunicationDevice, which exists from Android 12.
/// [isSupported] is false below that and every call becomes a no-op — the
/// settings screen says so rather than offering a control that does nothing.
class AudioRoutes {
  static const MethodChannel _channel = MethodChannel('laquete/audio_route');

  static Future<bool> isSupported() async {
    try {
      return await _channel.invokeMethod<bool>('isSupported') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<List<AudioRoute>> list() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('listDevices');
      if (raw == null) return [];
      return raw.map((e) {
        final m = Map<dynamic, dynamic>.from(e as Map);
        return AudioRoute(
          id: (m['id'] as num).toInt(),
          name: "${m['name'] ?? ''}",
          type: "${m['type'] ?? 'other'}",
          selected: m['selected'] == true,
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<bool> select(int id) async {
    try {
      return await _channel.invokeMethod<bool>('setDevice', {'id': id}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Hands routing back to Android.
  static Future<void> clear() async {
    try {
      await _channel.invokeMethod('clearDevice');
    } catch (_) {
      // Nothing to undo.
    }
  }

  static Future<void> speakerphone(bool on) async {
    try {
      await _channel.invokeMethod('setSpeakerphone', {'on': on});
    } catch (_) {
      // Left as the system had it.
    }
  }
}
