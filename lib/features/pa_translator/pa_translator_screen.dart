import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../httpclient.dart';

import '../../component/app_background.dart';
import '../../component/page_header.dart';
import 'ptt_button.dart';
import '../../config.dart';
import '../../localization/app_language_controller.dart';
import '../translator/services/api_translation_service.dart';
import '../translator/services/flutter_tts_service.dart';
import '../translator/services/package_speech_recognition_service.dart';
import '../translator/services/speech_recognition_service.dart';
import '../translator/services/text_to_speech_service.dart';
import '../translator/services/translation_service.dart';
import 'sound_channels_screen.dart';

/// One announcement made to the van.
class Announcement {
  final String spoken;
  final String translated;
  final DateTime at;

  Announcement({
    required this.spoken,
    required this.translated,
    required this.at,
  });
}

/// Public address: the guide speaks, the van hears it in the travellers'
/// language.
///
/// One way on purpose. This is the guide addressing a vehicle full of people,
/// not a conversation — a traveller who wants to reply does it from their own
/// phone through trip talk, where their turn reaches the guide as text.
///
/// **On audio routing.** This plays through whatever output the phone is
/// currently using and records from whatever input it is currently using. If
/// the van's PA is the connected Bluetooth speaker, or is plugged into the
/// headphone socket, the announcement comes out of it. Android will not let an
/// app record from one Bluetooth device while playing to a different one — a
/// phone holds a single hands-free connection — so the guide's headset and the
/// van's speaker cannot both be Bluetooth at the same time. Wire the PA in, or
/// use the phone's own microphone with a Bluetooth PA.
class PaTranslatorScreen extends StatefulWidget {
  /// The trip this is being announced on, when there is one.
  ///
  /// Announcements are copied into that booking's talk thread so a traveller
  /// who missed one — asleep, at the back, headphones on — can still read it
  /// and reply. Without a running trip the PA still works; it just has nowhere
  /// to file what was said.
  final String? reservationId;

  const PaTranslatorScreen({Key? key, this.reservationId}) : super(key: key);

  @override
  State<PaTranslatorScreen> createState() => _PaTranslatorScreenState();
}

class _PaTranslatorScreenState extends State<PaTranslatorScreen> {
  final SpeechRecognitionService _speech = PackageSpeechRecognitionService();
  final TextToSpeechService _tts = FlutterTextToSpeechService();
  final TranslationService _translator = ApiTranslationService();
  String _pendingAnnouncement = '';
  bool _speechReady = false;

  static const String _audienceKey = "pa_audience_language";

  /// The language the van hears. Remembered, because it is set once at the
  /// start of a trip and then not touched again.
  String _audience = 'sw';

  final List<Announcement> _history = [];
  bool _listening = false;
  bool _working = false;
  String _partial = "";
  String _error = "";

  /// The guide speaks in whatever language the app is set to.
  String get _guideLang => AppLanguageController.instance.languageCode;

  @override
  void initState() {
    super.initState();
    // The tablet's physical talk button drives the same hold/release
    // as the on-screen one, so a guide can speak without looking down.
    PttButton.start();
    PttButton.pressed.addListener(_onPtt);
    _loadAudience();
  }

  @override
  void dispose() {
    PttButton.pressed.removeListener(_onPtt);
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  static String _localeFor(String code) {
    switch (code) {
      case 'sw':
        return 'sw-KE';
      case 'fr':
        return 'fr-FR';
      case 'de':
        return 'de-DE';
      case 'es':
        return 'es-ES';
      case 'ar':
        return 'ar-001';
      case 'zh':
        return 'zh-CN';
      default:
        return 'en-US';
    }
  }

  Future<void> _loadAudience() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_audienceKey);
      if (saved != null && saved.isNotEmpty && mounted) {
        setState(() => _audience = saved);
      }
    } catch (_) {
      // Falls back to the default.
    }
  }

  Future<void> _setAudience(String code) async {
    setState(() => _audience = code);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_audienceKey, code);
    } catch (_) {
      // Honoured for this trip even if it is not remembered.
    }
  }

  /// Hardware button down starts the same capture the on-screen
  /// button does; up ends it. One path, so the two cannot diverge.
  void _onPtt() {
    if (!mounted) return;
    if (PttButton.pressed.value) {
      _startListening();
    } else {
      _stopListening();
    }
  }

  Future<void> _startListening() async {
    if (_listening || _working) return;

    final granted = await _speech.requestPermission();
    if (!granted) {
      setState(() => _error = _tr('Microphone permission is needed to speak.'));
      return;
    }
    if (!_speechReady) {
      _speechReady = true;
      if (mounted) setState(() => _error = _tr('Microphone is ready. Hold again to announce.'));
      return;
    }
    if (!mounted) return;
    setState(() {
      _listening = true;
      _partial = "";
      _error = "";
    });

    final heard = await _speech.recognize(
      localeId: _localeFor(_guideLang),
      onListeningStarted: () {},
      onPartialResult: (text) {
        if (mounted) setState(() => _partial = text);
      },
      onListeningEnded: () {
        if (mounted) setState(() => _listening = false);
      },
    );

    if (!mounted) return;
    setState(() {
      _listening = false;
      _partial = "";
    });

    final spoken = (heard ?? "").trim();
    if (spoken.isEmpty) {
      setState(() =>
          _error = _tr('Nothing was heard. Hold the button and speak.'));
      return;
    }
    // A guide must be able to catch a misheard safety or destination message
    // before it is broadcast to every passenger.
    setState(() => _pendingAnnouncement = spoken);
  }

  Future<void> _stopListening() async {
    if (_listening) await _speech.stop();
  }

  Future<void> _announce(String spoken) async {
    setState(() => _working = true);

    String translated = spoken;
    try {
      if (_audience != _guideLang) {
        translated = await _translator.translate(
          text: spoken,
          sourceLanguage: _guideLang,
          targetLanguage: _audience,
        );
      }
    } catch (_) {
      // Saying it in the wrong language beats saying nothing to a van of
      // people waiting, so the original is announced and the guide is told.
      if (mounted) {
        setState(() => _error = _tr('Could not translate. Said as spoken.'));
      }
    }

    if (!mounted) return;
    setState(() {
      _history.insert(
        0,
        Announcement(spoken: spoken, translated: translated, at: DateTime.now()),
      );
      _working = false;
    });

    try {
      await _tts.speak(text: translated, localeId: _localeFor(_audience));
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            _tr('This device has no voice for that language.'));
      }
    }

    // Filed after it has been said, not before: the van hearing it is the
    // point, and a slow network should never hold up the announcement.
    await _fileAnnouncement(spoken);
  }

  /// Copies the announcement into the trip's talk thread.
  ///
  /// Sent in the language the guide spoke it in, like any other turn — the
  /// server translates on the way out, so each traveller reads it in their own
  /// language rather than in whatever the van was set to.
  Future<void> _fileAnnouncement(String spoken) async {
    final reservationId = widget.reservationId;
    if (reservationId == null || reservationId.trim().isEmpty) return;

    try {
      await HttpClient().postPage(
        "${Globals.server}get_tourism.php",
        "rid=${jsonEncode({
              "HTTP_USER_AGENT": "ANDROID",
              "act": "get_tourism",
              "do": "send_trip_talk",
              "imei": Globals.deviceid,
              "reservationid": reservationId,
              "body": spoken,
              "source_lang": _guideLang,
              "kind": "announcement",
            })}",
        {"Content-Type": "application/x-www-form-urlencoded"},
      );
    } catch (_) {
      // The van heard it, which is what mattered. Not worth interrupting the
      // guide over a thread copy that did not land.
    }
  }

  Future<void> _repeat(Announcement item) async {
    try {
      await _tts.speak(text: item.translated, localeId: _localeFor(_audience));
    } catch (_) {
      // Reported the first time round; nothing new to say.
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
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_voice_rounded),
              tooltip: _tr('Sound channels'),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (context) => const SoundChannelsScreen(),
              )),
            ),
          ],
        ),
        body: AppBackground(
          child: Column(
            children: [
              PageHeader(
                title: _tr('Announce to the van'),
                subtitle: _tr('They hear it in their language'),
                height: 165,
              ),
              _audiencePicker(),
              if (_error.isNotEmpty) _errorBar(),
              Expanded(child: _historyList()),
              _composer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _audiencePicker() => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        color: Colors.white,
        child: Row(
          children: [
            Icon(Icons.campaign_rounded, size: 18, color: Globals.swatchColor),
            const SizedBox(width: 8),
            Text(_tr('Van hears'), style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButton<String>(
                value: _audience,
                isExpanded: true,
                underline: const SizedBox.shrink(),
                items: AppLanguageController.supportedLanguages
                    .map((l) => DropdownMenuItem(
                          value: l.code,
                          child: Text("${l.flag}  ${l.code.toUpperCase()}"),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) _setAudience(v);
                },
              ),
            ),
          ],
        ),
      );

  Widget _errorBar() => Container(
        width: double.infinity,
        color: const Color(0xFFFDECEA),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(_error,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFFC0392B))),
      );

  Widget _historyList() {
    if (_history.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 40),
          Icon(Icons.campaign_outlined, size: 46, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              _tr('Hold the button and speak. The van hears it in their language.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, height: 1.4),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: appListPadding(context, left: 12, top: 12, right: 12, bottom: 12),
      itemCount: _history.length,
      itemBuilder: (context, i) {
        final item = _history[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.translated,
                  style: const TextStyle(fontSize: 15, height: 1.35)),
              // What the guide actually said, so they can see whether the
              // machine understood them before it went out to the van.
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  item.spoken,
                  style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey.shade600),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _repeat(item),
                  icon: const Icon(Icons.replay_rounded, size: 16),
                  label: Text(_tr('Say again')),
                  style: TextButton.styleFrom(
                      foregroundColor: Globals.swatchColor,
                      visualDensity: VisualDensity.compact),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _composer() => Container(
        width: double.infinity,
        color: Colors.white,
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, 20 + MediaQuery.of(context).viewPadding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_pendingAnnouncement.isNotEmpty) ...[
              TextFormField(
                initialValue: _pendingAnnouncement,
                maxLines: 3,
                onChanged: (value) => _pendingAnnouncement = value,
                decoration: InputDecoration(
                  labelText: _tr('Review announcement before sending'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _working ? null : () async {
                    final announcement = _pendingAnnouncement.trim();
                    if (announcement.isEmpty) return;
                    setState(() => _pendingAnnouncement = '');
                    await _announce(announcement);
                  },
                  icon: const Icon(Icons.campaign_rounded),
                  label: Text(_tr('Translate and announce')),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (_listening || _partial.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _partial.isEmpty ? _tr('Listening...') : _partial,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13,
                      color: _partial.isEmpty
                          ? Globals.swatchColor
                          : Colors.grey.shade800),
                ),
              ),
            GestureDetector(
              onLongPressStart: (_) => _startListening(),
              onLongPressEnd: (_) => _stopListening(),
              child: Container(
                height: 66,
                decoration: BoxDecoration(
                  color:
                      _listening ? const Color(0xFFC0392B) : Globals.swatchColor,
                  borderRadius: BorderRadius.circular(33),
                ),
                child: Center(
                  child: _working
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                                _listening
                                    ? Icons.mic
                                    : Icons.campaign_rounded,
                                color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              _listening
                                  ? _tr('Release to announce')
                                  : _tr('Hold to announce'),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      );
}
