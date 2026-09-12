import 'package:flutter/material.dart';

import '../../component/app_background.dart';
import '../../component/page_header.dart';
import '../../config.dart';
import '../../localization/app_language_controller.dart';
import '../translator/services/flutter_tts_service.dart';
import '../translator/services/text_to_speech_service.dart';
import 'audio_routes.dart';
import 'ptt_button.dart';

/// Where the guide's voice goes, and where the van's announcements come out.
///
/// The honest scope of this screen: Android lets an app choose **one**
/// communication device at a time — the microphone and earpiece move together.
/// So this picks the device the guide talks and listens through, and offers a
/// switch to force announcements out of the loudspeaker for a PA wired into
/// the phone. It cannot run a Bluetooth headset and a Bluetooth PA at once;
/// no app can, because a phone holds a single hands-free connection.
///
/// The Test buttons matter more than the pickers. Whether the sound actually
/// reaches the van depends on how the vehicle is wired, and the only reliable
/// way to know is to press it and listen.
class SoundChannelsScreen extends StatefulWidget {
  const SoundChannelsScreen({Key? key}) : super(key: key);

  @override
  State<SoundChannelsScreen> createState() => _SoundChannelsScreenState();
}

class _SoundChannelsScreenState extends State<SoundChannelsScreen> {
  final TextToSpeechService _tts = FlutterTextToSpeechService();

  List<AudioRoute> _routes = [];
  bool _supported = true;
  bool _loading = true;
  int? _selectedId;

  @override
  void initState() {
    super.initState();
    _load();
    PttButton.start();
    PttButton.lastKey.addListener(_onKeySeen);
    PttButton.lastSignal.addListener(_onSignal);
  }

  /// While the binding card is open, the next key press becomes the button.
  void _onKeySeen() {
    if (!_learning || !mounted) return;
    final code = PttButton.lastKey.value;
    if (code == null) return;
    setState(() => _learning = false);
    PttButton.bind(code).then((_) {
      if (mounted) setState(() {});
    });
  }

  /// Redraw when anything at all arrives from the tablet, so the guide can see
  /// whether the button is reaching the app.
  void _onSignal() {
    if (mounted) setState(() {});
  }

  bool _learning = false;

  @override
  void dispose() {
    PttButton.lastKey.removeListener(_onKeySeen);
    PttButton.lastSignal.removeListener(_onSignal);
    _tts.stop();
    super.dispose();
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  Future<void> _load() async {
    final supported = await AudioRoutes.isSupported();
    final routes = supported ? await AudioRoutes.list() : <AudioRoute>[];
    if (!mounted) return;
    setState(() {
      _supported = supported;
      _routes = routes;
      _loading = false;
      for (final r in routes) {
        if (r.selected) _selectedId = r.id;
      }
    });
  }

  Future<void> _choose(AudioRoute route) async {
    final ok = await AudioRoutes.select(route.id);
    if (!mounted) return;
    setState(() => _selectedId = ok ? route.id : _selectedId);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_tr('That device could not be selected.')),
      ));
    }
  }

  Future<void> _test(String what) async {
    try {
      await _tts.speak(
        text: _tr('This is a test of the van sound'),
        localeId: 'en-US',
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_tr('This device has no voice for that language.')),
      ));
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
          child: ListView(
            // Vertical only, so the banner spans the screen; the reading
            // column is applied to the cards below it.
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              PageHeader(
                title: _tr('Sound channels'),
                subtitle: _tr('Guide headset and van speaker'),
                height: 165,
              ),
              const SizedBox(height: 12),
              Padding(
                padding: appListPadding(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else ...[
                      if (!_supported) _unsupportedNote(),
                      _limitNote(),
                      _driverComCard(),
                      _vanComCard(),
                      _pttCard(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card({required String title, required List<Widget> children}) =>
      Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );

  Widget _unsupportedNote() => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFDECEA),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          _tr('This phone is too old to choose the audio device. Android decides it.'),
          style: const TextStyle(fontSize: 12.5, color: Color(0xFFC0392B)),
        ),
      );

  Widget _limitNote() => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4EE),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBFDDCB)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline_rounded,
                size: 18, color: Color(0xFF0B7A4B)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _tr('A phone can use one Bluetooth audio device at a time. Use a Bluetooth headset with a wired van speaker, or the phone microphone with a Bluetooth van speaker.'),
                style: const TextStyle(fontSize: 12.5, height: 1.35),
              ),
            ),
          ],
        ),
      );

  /// Binding the tablet's physical talk button.
  ///
  /// Vendors do not agree on a keycode for it, so the guide presses theirs once
  /// and the app remembers whatever arrives. That is the only approach that
  /// works on a model nobody has tested.
  Widget _pttCard() => _card(
        title: _tr('Push-to-talk button'),
        children: [
          Text(
            _tr('Bind the talk button on the side of the tablet, so you can speak without looking at the screen.'),
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          if (_learning)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Globals.swatchColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_tr('Press the talk button now.'),
                            style: const TextStyle(fontSize: 13)),
                        // If this stays empty while the button is held, the
                        // tablet is not sending anything the app can receive -
                        // which is worth knowing and cannot be guessed at.
                        Text(
                          PttButton.lastSignal.value ??
                              _tr('Nothing received yet.'),
                          style: TextStyle(
                              fontSize: 11.5, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    PttButton.isBroadcast
                        ? _tr('Tablet talk button detected. Nothing to bind.')
                        : PttButton.isBound
                            ? "${_tr('Bound to key')} ${PttButton.boundCode}"
                            : _tr('No button bound yet'),
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _learning = true),
                  child: Text(PttButton.isBound
                      ? _tr('Change')
                      : _tr('Bind a button')),
                ),
                if (PttButton.isBound)
                  TextButton(
                    onPressed: () async {
                      await PttButton.unbind();
                      if (mounted) setState(() {});
                    },
                    child: Text(_tr('Clear'),
                        style: const TextStyle(color: Color(0xFFC0392B))),
                  ),
              ],
            ),
        ],
      );

  Widget _driverComCard() => _card(
        title: _tr('Driver com'),
        children: [
          Text(
            _tr('The device you talk and listen through.'),
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          if (_routes.isEmpty)
            Text(_tr('No audio devices reported.'),
                style: TextStyle(color: Colors.grey.shade600))
          else
            ..._routes.map((r) => RadioListTile<int>(
                  value: r.id,
                  groupValue: _selectedId,
                  onChanged: _supported ? (_) => _choose(r) : null,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r.label, style: const TextStyle(fontSize: 14)),
                  subtitle: Text(
                    r.isBluetooth
                        ? _tr('Bluetooth')
                        : r.isSpeaker
                            ? _tr('Loudspeaker')
                            : _tr('Wired'),
                    style: const TextStyle(fontSize: 11.5),
                  ),
                )),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _test('driver'),
              icon: const Icon(Icons.volume_up_rounded, size: 18),
              label: Text(_tr('Test')),
              style: TextButton.styleFrom(foregroundColor: Globals.swatchColor),
            ),
          ),
        ],
      );

  Widget _vanComCard() => _card(
        title: _tr('Van com'),
        children: [
          Text(
            _tr('Where announcements come out. Use the loudspeaker when the van PA is wired into the phone.'),
            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await AudioRoutes.speakerphone(true);
                    await _load();
                  },
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: Text(_tr('Loudspeaker')),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Globals.swatchColor,
                      side: BorderSide(color: Globals.swatchColor)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await AudioRoutes.clear();
                    await _load();
                  },
                  icon: const Icon(Icons.settings_backup_restore_rounded,
                      size: 18),
                  label: Text(_tr('System default')),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey.shade700,
                      side: BorderSide(color: Colors.grey.shade400)),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _test('van'),
              icon: const Icon(Icons.campaign_rounded, size: 18),
              label: Text(_tr('Test the van sound')),
              style: TextButton.styleFrom(foregroundColor: Globals.swatchColor),
            ),
          ),
        ],
      );
}
