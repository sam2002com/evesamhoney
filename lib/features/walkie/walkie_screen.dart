import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../component/app_background.dart';
import '../../component/page_header.dart';
import '../../config.dart';
import '../../httpclient.dart';
import '../../localization/app_language_controller.dart';
import '../pa_translator/ptt_button.dart';
import 'walkie_service.dart';

final HttpClient _httpClient = HttpClient();

/// Vehicle-to-vehicle radio for guides working the same park.
///
/// Half duplex, like the radio it replaces: one guide talks, the rest hear it.
/// The channel is decided by the server from where the guide actually is, so
/// two vehicles in different reserves are never on the same one and nobody has
/// to pick a frequency.
class WalkieScreen extends StatefulWidget {
  const WalkieScreen({Key? key}) : super(key: key);

  @override
  State<WalkieScreen> createState() => _WalkieScreenState();
}

class _WalkieScreenState extends State<WalkieScreen> {
  final WalkieService _radio = WalkieService();

  bool _loading = true;

  /// True while the next key press is being captured as the talk button.
  ///
  /// Binding lives here as well as in Sound channels because this is the
  /// screen a guide is on when they find the key does nothing, and sending
  /// them somewhere else to fix it is how it stays unfixed.
  bool _learning = false;
  String _error = "";
  String _park = "";
  String _channel = "";

  @override
  void initState() {
    super.initState();
    PttButton.start();
    PttButton.pressed.addListener(_onPtt);
    PttButton.lastKey.addListener(_onKeySeen);
    _radio.state.addListener(_onState);
    _open();
  }

  @override
  void dispose() {
    PttButton.pressed.removeListener(_onPtt);
    PttButton.lastKey.removeListener(_onKeySeen);
    _radio.state.removeListener(_onState);
    _radio.dispose();
    super.dispose();
  }

  /// While binding, the next key the tablet sends becomes the talk button.
  void _onKeySeen() {
    if (!_learning || !mounted) return;
    final code = PttButton.lastKey.value;
    if (code == null) return;
    setState(() => _learning = false);
    PttButton.bind(code).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _onState() {
    if (mounted) setState(() {});
  }

  /// The tablet's side button, and the on-screen one, drive the same path.
  void _onPtt() {
    if (!mounted || _loading) return;
    if (PttButton.pressed.value) {
      _radio.startTalking();
    } else {
      _radio.stopTalking();
    }
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  Future<void> _open() async {
    setState(() {
      _loading = true;
      _error = "";
    });

    Position? here;
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission != LocationPermission.denied &&
            permission != LocationPermission.deniedForever) {
          here = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.low,
            timeLimit: const Duration(seconds: 20),
          );
        }
      }
    } catch (_) {
      // Handled by the null check below.
    }

    if (here == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _tr('Turn on location — the channel depends on which park you are in.');
        });
      }
      return;
    }

    try {
      final response = await _httpClient.postPage(
        "${Globals.server}get_tourism.php",
        "rid=${jsonEncode({
              "HTTP_USER_AGENT": "ANDROID",
              "act": "get_tourism",
              "do": "get_walkie_config",
              "imei": Globals.deviceid,
              "latitude": here.latitude,
              "longitude": here.longitude,
            })}",
        {"Content-Type": "application/x-www-form-urlencoded"},
      );
      if (!mounted) return;
      final decoded = jsonDecode(response);
      if (decoded["status"] != "Ok") {
        setState(() {
          _loading = false;
          _error = "${decoded["statusMessage"] ?? _tr('The radio is not available.')}";
        });
        return;
      }

      final row = List.from(decoded["data"]);
      setState(() {
        _channel = "${row[1]}";
        _park = "${row[2]}";
        _loading = false;
      });

      await _radio.connect(wsUrl: "${row[0]}", channel: _channel);
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _tr('Could not reach the radio.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.instance;
    return AnimatedBuilder(
      animation: t,
      builder: (context, _) => Scaffold(
        backgroundColor: AppBackground.ground,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: AppBackground(
          child: Column(
            children: [
              PageHeader(
                title: _tr('Radio'),
                subtitle: _park.isEmpty
                    ? _tr('Guides in this park')
                    : _park,
                height: 165,
              ),
              Expanded(child: _body()),
              _talkButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.radio_outlined, size: 46, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(_error,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700, height: 1.4)),
              const SizedBox(height: 14),
              TextButton(onPressed: _open, child: Text(_tr('Try again'))),
            ],
          ),
        ),
      );
    }

    final state = _radio.state.value;
    final IconData icon;
    final String label;
    final Color colour;

    switch (state) {
      case WalkieState.talking:
        icon = Icons.mic;
        label = _tr('You are on air');
        colour = const Color(0xFFC0392B);
        break;
      case WalkieState.busy:
        icon = Icons.hearing;
        label = _tr('Someone else is talking');
        colour = const Color(0xFF8A6110);
        break;
      case WalkieState.listening:
        icon = Icons.radio_rounded;
        label = _tr('Listening');
        colour = const Color(0xFF0B7A4B);
        break;
      case WalkieState.connecting:
        icon = Icons.sync_rounded;
        label = _tr('Connecting');
        colour = Colors.grey.shade600;
        break;
      case WalkieState.failed:
        icon = Icons.error_outline_rounded;
        label = _radio.lastError.value.isEmpty
            ? _tr('Radio unavailable')
            : _radio.lastError.value;
        colour = const Color(0xFFC0392B);
        break;
      case WalkieState.idle:
        icon = Icons.radio_outlined;
        label = _tr('Off');
        colour = Colors.grey.shade600;
        break;
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: colour),
          const SizedBox(height: 12),
          Text(label,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600, color: colour)),
          const SizedBox(height: 6),
          Text(
            _channel.isEmpty ? "" : "${_tr('Channel')}: $_channel",
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
          ),
          if (_learning) ...[
            const SizedBox(height: 14),
            const SizedBox(
                width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(height: 8),
            Text(_tr('Press the tablet talk button now.'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5)),
            // If this stays empty while the button is held, the tablet is not
            // sending anything the app can receive - worth seeing right here
            // rather than being left to wonder.
            Text(PttButton.lastSignal.value ?? _tr('Nothing received yet.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ] else if (!PttButton.isReady) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => setState(() => _learning = true),
              icon: const Icon(Icons.radio_button_checked, size: 18),
              label: Text(_tr('Bind the tablet talk button'),
                  style: const TextStyle(fontSize: 12.5)),
            ),
            Text(_tr('So you can talk without the screen.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              PttButton.isBroadcast
                  ? _tr('Tablet talk button ready.')
                  : "${_tr('Talk button')}: ${PttButton.boundCode}",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            TextButton(
              onPressed: () async {
                await PttButton.unbind();
                if (mounted) setState(() => _learning = true);
              },
              child: Text(_tr('Change'), style: const TextStyle(fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _talkButton() {
    final talking = _radio.state.value == WalkieState.talking;
    final ready = !_loading &&
        _error.isEmpty &&
        _radio.state.value != WalkieState.failed;

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 20 + MediaQuery.of(context).viewPadding.bottom),
      child: GestureDetector(
        onLongPressStart: (_) {
          if (ready) _radio.startTalking();
        },
        onLongPressEnd: (_) {
          if (ready) _radio.stopTalking();
        },
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            color: !ready
                ? Colors.grey.shade400
                : talking
                    ? const Color(0xFFC0392B)
                    : Globals.swatchColor,
            borderRadius: BorderRadius.circular(36),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(talking ? Icons.mic : Icons.mic_none_rounded,
                    color: Colors.white, size: 26),
                const SizedBox(width: 10),
                Text(
                  talking ? _tr('Release to stop') : _tr('Hold to talk'),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 17),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
