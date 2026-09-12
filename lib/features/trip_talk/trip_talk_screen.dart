import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../component/app_background.dart';
import '../../component/page_header.dart';
import '../pa_translator/ptt_button.dart';
import '../../config.dart';
import '../../httpclient.dart';
import '../../localization/app_language_controller.dart';
import 'position_reporter.dart';
import '../translator/services/flutter_tts_service.dart';
import '../translator/services/package_speech_recognition_service.dart';
import '../translator/services/speech_recognition_service.dart';
import '../translator/services/text_to_speech_service.dart';

final HttpClient _httpClient = HttpClient();

Future<Map<String, dynamic>?> _post(Map<String, dynamic> body) async {
  body.addAll({
    "HTTP_USER_AGENT": "ANDROID",
    "act": "get_tourism",
    "imei": Globals.deviceid,
  });
  final headers = {"Content-Type": "application/x-www-form-urlencoded"};
  final response = await _httpClient.postPage(
      "${Globals.server}get_tourism.php", "rid=${jsonEncode(body)}", headers);
  if (response.isEmpty) return null;
  return jsonDecode(response) as Map<String, dynamic>;
}

/// One spoken turn.
/// Row: 0 id, 1 sender_role, 2 sender_names, 3 text in my language,
///      4 original text, 5 source_lang, 6 created_at, 7 mine
class TalkTurn {
  final String id;
  final String senderRole;
  final String senderName;
  final String shown;
  final String original;
  final String sourceLang;
  final String createdAt;
  final bool mine;

  /// 'announcement' when the guide said it over the van's public address, so
  /// it can be shown as something said to everyone rather than a message that
  /// went unanswered.
  final String kind;

  TalkTurn({
    required this.id,
    required this.senderRole,
    required this.senderName,
    required this.shown,
    required this.original,
    required this.sourceLang,
    required this.createdAt,
    required this.mine,
    required this.kind,
  });

  factory TalkTurn.fromArray(List d) => TalkTurn(
        id: "${d[0]}",
        senderRole: "${d[1]}",
        senderName: "${d[2]}",
        shown: "${d[3]}",
        original: "${d[4]}",
        sourceLang: "${d[5]}",
        createdAt: "${d[6]}",
        mine: "${d[7]}" == "1",
        kind: d.length > 8 ? "${d[8]}" : "talk",
      );

  /// The other side's words are worth hearing in the original when the
  /// translation reads oddly — the guide's Swahili often carries more than
  /// the machine gives back.
  bool get differsFromOriginal => original.trim() != shown.trim();

  bool get isAnnouncement => kind == 'announcement';
}

/// Translated push-to-talk between a traveller and their guide.
///
/// Deliberately turn-based rather than a live call: speech translation needs a
/// finished sentence before it can do anything, so a duplex line would either
/// talk over itself or lag. Holding a button to speak makes the turn-taking
/// the interface rather than a defect.
///
/// No audio leaves the phone. Recognition happens on the device, the text is
/// sent, and the other side's phone speaks it — which is what makes this
/// usable on a park road, and means no recording of anyone is stored.
class TripTalkScreen extends StatefulWidget {
  final String reservationId;

  /// What to call the other party in the header.
  final String counterpartLabel;

  const TripTalkScreen({
    Key? key,
    required this.reservationId,
    required this.counterpartLabel,
  }) : super(key: key);

  @override
  State<TripTalkScreen> createState() => _TripTalkScreenState();
}

class _TripTalkScreenState extends State<TripTalkScreen>
    with WidgetsBindingObserver {
  final SpeechRecognitionService _speech = PackageSpeechRecognitionService();
  final TextToSpeechService _tts = FlutterTextToSpeechService();
  final ScrollController _scroll = ScrollController();

  List<TalkTurn> _turns = [];
  bool _loading = true;
  bool _open = false;
  String _closedReason = "";
  bool _reachable = true;

  /// Turns already announced, so a turn is read out once and not again on
  /// every poll. Ids rather than a count, because a poll can bring several.
  final Set<String> _announced = {};

  /// Set after the first load. Without it, opening a thread would read the
  /// entire history aloud.
  bool _primed = false;

  /// Whether an arriving turn is read out loud. Remembered per device: a guide
  /// with a group, or a traveller in a quiet lodge, should not have to silence
  /// it again every time they open the thread. The buzz is not affected —
  /// that is the silent half, and turning off the voice should not also make
  /// arrivals invisible.
  bool _speakAloud = true;
  static const String _speakAloudKey = "trip_talk_speak_aloud";

  AppLifecycleState _lifecycle = AppLifecycleState.resumed;
  bool _listening = false;
  bool _sending = false;
  String _partial = "";
  Timer? _poll;

  String get _lang => AppLanguageController.instance.languageCode;

  /// The device locale speech recognition expects, e.g. sw-KE for Swahili.
  String get _speechLocale {
    switch (_lang) {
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
  }

  @override
  void initState() {
    super.initState();
    // The tablet's physical talk button drives the same hold/release
    // as the on-screen one, so a guide can speak without looking down.
    PttButton.start();
    PttButton.pressed.addListener(_onPtt);
    WidgetsBinding.instance.addObserver(this);
    _loadSpeakAloud();
    // The gate asks where the traveller is, so tell it before asking. On the
    // guide's phone this is a no-op the server ignores - only the traveller's
    // position is what the rule is about.
    PositionReporter.reportIfDue().then((_) {
      if (mounted) _refresh(background: true);
    });
    _refresh();
    // Background only: this screen is a conversation, and a spinner every few
    // seconds in the middle of one is worse than a slightly stale thread.
    _poll = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_listening && !_sending) _refresh(background: true);
    });
  }

  @override
  void dispose() {
    PttButton.pressed.removeListener(_onPtt);
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _speech.stop();
    _tts.stop();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadSpeakAloud() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_speakAloudKey);
      if (saved != null && mounted) setState(() => _speakAloud = saved);
    } catch (_) {
      // Falls back to speaking, which is the behaviour that was asked for.
    }
  }

  Future<void> _toggleSpeakAloud() async {
    final next = !_speakAloud;
    setState(() => _speakAloud = next);
    if (!next) await _tts.stop();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_speakAloudKey, next);
    } catch (_) {
      // Not remembered, but honoured for this visit.
    }
  }

  String _tr(String s) =>
      AppLanguageController.instance.translateDerivedText(s);

  Future<void> _refresh({bool background = false}) async {
    if (!background && mounted) setState(() => _loading = true);
    try {
      final status = await _post({
        "do": "trip_talk_status",
        "reservationid": widget.reservationId,
      });
      if (!mounted) return;
      if (status != null && status["status"] == "Ok") {
        final row = List.from(status["data"] ?? []);
        setState(() {
          _reachable = true;
          _open = row.isNotEmpty && "${row[0]}" == "1";
          _closedReason = row.length > 1 ? "${row[1]}" : "";
        });
      } else {
        // The server answered with something this screen cannot read. That is
        // not the same as the trip being over, and saying so is the difference
        // between a five minute diagnosis and an hour of guessing.
        setState(() {
          _reachable = false;
          _open = false;
        });
      }

      final thread = await _post({
        "do": "load_trip_talk",
        "reservationid": widget.reservationId,
        "lang": _lang,
      });
      if (!mounted) return;
      if (thread != null && thread["status"] == "Ok") {
        setState(() {
          _turns = List.from(thread["data"] ?? [])
              .map((e) => TalkTurn.fromArray(List.from(e)))
              .toList();
        });
      }
    } catch (_) {
      // A dropped request leaves the thread as it was, but the composer should
      // not claim the trip is over when the truth is we never heard back.
      if (mounted) setState(() => _reachable = false);
    }
    if (mounted) setState(() => _loading = false);
    _scrollToEnd();
    await _announceNewTurns();
  }

  /// Buzzes and reads out anything the other side has just said.
  ///
  /// Only while this screen is actually in front of someone: the poll keeps
  /// running when the app is backgrounded, and a phone that talks to itself in
  /// a pocket is worse than a missed message. Nothing is announced twice, and
  /// nothing is announced while the microphone is open, because the recogniser
  /// would hear the phone's own voice and send it back.
  Future<void> _announceNewTurns() async {
    final incoming = _turns.where((t) => !t.mine).toList();

    // First load only records what is already there - opening a thread should
    // not read its whole history aloud.
    if (!_primed) {
      _announced.addAll(incoming.map((t) => t.id));
      _primed = true;
      return;
    }

    final fresh =
        incoming.where((t) => !_announced.contains(t.id)).toList();
    if (fresh.isEmpty) return;
    _announced.addAll(fresh.map((t) => t.id));

    if (!mounted ||
        _lifecycle != AppLifecycleState.resumed ||
        _listening ||
        _sending) {
      return;
    }

    HapticFeedback.mediumImpact();

    if (!_speakAloud) return;

    for (final turn in fresh) {
      if (!mounted || _listening) break;
      try {
        // turn.shown is already in the reader's selected language, so this
        // reads out the translation rather than what was actually said.
        await _tts.speak(text: turn.shown, localeId: _speechLocale);
      } catch (_) {
        // No voice installed for this language, or the engine refused. The
        // text is on screen either way.
        break;
      }
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_tr(message))));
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
    if (_listening || _sending || !_open) return;

    final granted = await _speech.requestPermission();
    if (!granted) {
      _toast('Microphone permission is needed to speak.');
      return;
    }
    if (!mounted) return;
    setState(() {
      _listening = true;
      _partial = "";
    });

    final heard = await _speech.recognize(
      localeId: _speechLocale,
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
      _toast('Nothing was heard. Hold the button and speak.');
      return;
    }
    await _send(spoken);
  }

  Future<void> _stopListening() async {
    if (!_listening) return;
    await _speech.stop();
  }

  Future<void> _send(String body) async {
    setState(() => _sending = true);
    try {
      final sent = await _post({
        "do": "send_trip_talk",
        "reservationid": widget.reservationId,
        "body": body,
        "source_lang": _lang,
      });
      if (!mounted) return;
      if (sent == null || sent["status"] != "Ok") {
        _toast("${sent?["statusMessage"] ?? 'Could not send that.'}");
      } else {
        await _refresh(background: true);
      }
    } catch (_) {
      _toast('Could not send that. Please try again.');
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _speak(TalkTurn turn) async {
    await _tts.speak(text: turn.shown, localeId: _speechLocale);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLanguageController.instance;
    return AnimatedBuilder(
      animation: t,
      builder: (context, _) => Scaffold(
        backgroundColor: AppBackground.ground,
        // Transparent over the banner, which carries the title instead.
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: _speakAloud
                  ? _tr('Stop reading messages aloud')
                  : _tr('Read messages aloud'),
              icon: Icon(_speakAloud
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded),
              onPressed: _toggleSpeakAloud,
            ),
          ],
        ),
        body: AppBackground(
          child: Column(
            children: [
              PageHeader(
                title: "${_tr('Talk to')} ${widget.counterpartLabel}",
                subtitle: _open
                    ? _tr('Hold to talk')
                    : _tr('Not available right now'),
                height: 165,
              ),
              _languageNote(),
              Expanded(
                child: _loading && _turns.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : _turns.isEmpty
                        ? _emptyState()
                        : ListView.builder(
                            controller: _scroll,
                            padding: appListPadding(
                                context, left: 12, top: 12, right: 12, bottom: 12),
                            itemCount: _turns.length,
                            itemBuilder: (context, i) => _bubble(_turns[i]),
                          ),
              ),
              _composer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _languageNote() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        color: Globals.swatchColor.withValues(alpha: 0.10),
        child: Text(
          "${_tr('You speak and read in your own language. They see it in theirs.')}",
          style: const TextStyle(fontSize: 12),
        ),
      );

  Widget _emptyState() => ListView(
        children: [
          const SizedBox(height: 60),
          Icon(Icons.record_voice_over_outlined,
              size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              _tr('Hold the button and say something. They will read it in their own language.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, height: 1.4),
            ),
          ),
        ],
      );

  Widget _bubble(TalkTurn turn) {
    final mine = turn.mine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: turn.isAnnouncement
              ? const Color(0xFFFFF6E0)
              : mine
                  ? Globals.swatchColor.withValues(alpha: 0.14)
                  : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: turn.isAnnouncement
                ? const Color(0xFFE0B45C)
                : Colors.black.withValues(alpha: 0.06),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            // Said to the whole vehicle, not to this traveller. Without the
            // label a broadcast reads as a personal message nobody answered.
            if (turn.isAnnouncement)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.campaign_rounded,
                        size: 15, color: Color(0xFF8A6110)),
                    const SizedBox(width: 5),
                    Text(
                      _tr('Announcement to everyone'),
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF8A6110)),
                    ),
                  ],
                ),
              ),
            Text(turn.shown, style: const TextStyle(fontSize: 15, height: 1.35)),
            // What they actually said, when the translation changed it. A guide
            // reading "Tuko njiani" under the English can tell whether the
            // machine understood them.
            if (!mine && turn.differsFromOriginal)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  turn.original,
                  style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey.shade600),
                ),
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  turn.createdAt.length > 16
                      ? turn.createdAt.substring(11, 16)
                      : turn.createdAt,
                  style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
                ),
                if (!mine) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => _speak(turn),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.volume_up_rounded,
                            size: 16, color: Globals.swatchColor),
                        const SizedBox(width: 3),
                        Text(_tr('Play'),
                            style: TextStyle(
                                fontSize: 11, color: Globals.swatchColor)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _composer() {
    if (!_open) {
      return Container(
        width: double.infinity,
        color: Colors.white,
        padding: EdgeInsets.fromLTRB(
            16, 14, 16, 20 + MediaQuery.of(context).viewPadding.bottom),
        child: Row(
          children: [
            Icon(Icons.lock_outline_rounded,
                size: 18, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                !_reachable
                    ? _tr('Could not reach the server. Please try again.')
                    : _closedReason.isEmpty
                        ? _tr('This is only available while the trip is running')
                        : _tr(_closedReason),
                style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      color: Colors.white,
      // The gesture bar sits over the bottom of the body, and the hold-to-talk
      // button is the last thing on the page - without the view inset it ends
      // up underneath it.
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, 20 + MediaQuery.of(context).viewPadding.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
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
            // Hold to talk, release to send — the turn-taking translation
            // needs, made into the control rather than hidden behind it.
            onLongPressStart: (_) => _startListening(),
            onLongPressEnd: (_) => _stopListening(),
            child: Container(
              height: 62,
              decoration: BoxDecoration(
                color: _listening ? const Color(0xFFC0392B) : Globals.swatchColor,
                borderRadius: BorderRadius.circular(31),
              ),
              child: Center(
                child: _sending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_listening ? Icons.mic : Icons.mic_none_rounded,
                              color: Colors.white),
                          const SizedBox(width: 8),
                          Text(
                            _listening
                                ? _tr('Release to send')
                                : _tr('Hold to talk'),
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 15),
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
}
