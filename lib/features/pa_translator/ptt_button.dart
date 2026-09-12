import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The rugged tablet's physical push-to-talk key.
///
/// There is no standard keycode for it. Ulefone, Cat and Blackview each pick
/// their own — F1-F4, 0x11d, or something undocumented — and it differs between
/// models from the same maker. So rather than ship a guess, the app listens to
/// every key the system does not already own and lets the guide press their
/// button once to bind it. That works on a tablet nobody has tested, which a
/// hardcoded keycode does not.
///
/// A guide with gloves on, on a track, is not going to find a button on glass.
/// This is the difference between the feature being usable in a vehicle and
/// being a demo.
class PttButton {
  static const MethodChannel _channel = MethodChannel('laquete/hardware_key');
  static const String _prefsKey = 'ptt_keycode';

  static bool _started = false;
  static int? _boundCode;

  /// Fired when the bound key goes down and up.
  static final ValueNotifier<bool> pressed = ValueNotifier<bool>(false);

  /// Every key seen, bound or not. The binding screen watches this; nothing
  /// else should.
  static final ValueNotifier<int?> lastKey = ValueNotifier<int?>(null);

  /// A description of the last signal of any kind, for the binding screen.
  ///
  /// Worth showing, because "the button does nothing" has two very different
  /// causes — the key arriving but not being bound, and the tablet not sending
  /// anything the app can see — and the guide can tell them apart at a glance
  /// only if the screen says which is happening.
  static final ValueNotifier<String?> lastSignal = ValueNotifier<String?>(null);

  /// Whether the tablet announces its talk button by broadcast, in which case
  /// there is nothing to bind.
  static bool _broadcast = false;
  static bool get isBroadcast => _broadcast;

  /// Ready to talk: either the tablet broadcasts, or a key has been bound.
  static bool get isReady => _broadcast || _boundCode != null;

  static int? get boundCode => _boundCode;
  static bool get isBound => _boundCode != null;

  /// Starts listening. Safe to call more than once.
  static Future<void> start() async {
    if (!_started) {
      _started = true;
      _channel.setMethodCallHandler(_onCall);
    }
    if (_boundCode == null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getInt(_prefsKey);
        if (saved != null) {
          _boundCode = saved;
          await _claimKey(saved);
        }
      } catch (_) {
        // Unbound; the guide can bind it again from the settings screen.
      }
    }
  }

  static Future<void> bind(int code) async {
    _boundCode = code;
    await _claimKey(code);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsKey, code);
    } catch (_) {
      // Held for this run even if it is not remembered.
    }
  }

  static Future<void> unbind() async {
    _boundCode = null;
    pressed.value = false;
    try {
      await _channel.invokeMethod('clearPttKey');
    } catch (_) {
      // Not Android, or the activity is gone; nothing to release.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {
      // Nothing to undo.
    }
  }

  /// Tells the activity to swallow this key rather than pass it on.
  ///
  /// Without it the tablet's own handler still sees the press, and on a long
  /// hold - which is how push-to-talk is used - the firmware opens its custom
  /// key settings on top of the app while the guide is talking.
  static Future<void> _claimKey(int code) async {
    try {
      await _channel.invokeMethod('setPttKey', {'code': code});
    } catch (_) {
      // Older build of the host, or not Android. The key still works; the
      // firmware's own action just is not suppressed.
    }
  }

  static Future<dynamic> _onCall(MethodCall call) async {
    final args = Map<dynamic, dynamic>.from(call.arguments as Map);

    // The broadcast form needs no binding: an intent that says PTT is the talk
    // button, and nothing else is.
    if (call.method == 'ptt') {
      _broadcast = true;
      final down = "${args['action']}" == 'down';
      lastSignal.value = 'Tablet talk button (${args['source']})';
      if (pressed.value != down) pressed.value = down;
      return null;
    }

    if (call.method != 'key') return null;
    final code = (args['code'] as num?)?.toInt();
    final action = "${args['action']}";
    if (code == null) return null;

    lastKey.value = code;
    lastSignal.value = 'Key $code';

    if (_boundCode != null && code == _boundCode) {
      // Only changed on a real edge: some keys repeat their down event, and a
      // repeat must not read as a second press.
      final down = action == 'down';
      if (pressed.value != down) pressed.value = down;
    }
    return null;
  }
}
