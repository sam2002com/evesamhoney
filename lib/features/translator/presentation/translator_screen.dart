import 'package:flutter/material.dart';

import '../../../component/loading.dart';
import '../../../config.dart';
import '../../../localization/app_language_controller.dart';
import '../domain/translator_controller.dart';
import '../models/conversation_entry.dart';
import '../models/translator_language.dart';
import '../models/translator_state.dart';
import '../services/translator_feature_dependencies.dart';

class TranslatorScreen extends StatefulWidget {
  final TranslatorController? controller;

  const TranslatorScreen({super.key, this.controller});

  @override
  State<TranslatorScreen> createState() => _TranslatorScreenState();
}

class _TranslatorScreenState extends State<TranslatorScreen> {
  late final TranslatorController _controller;
  late final bool _ownsController;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    final deps = TranslatorFeatureDependencies.production();
    _controller = widget.controller ??
        TranslatorController(
          speechRecognitionService: deps.speechRecognitionService,
          translationService: deps.translationService,
          textToSpeechService: deps.textToSpeechService,
          connectivityService: deps.connectivityService,
          historyRepository: deps.historyRepository,
          languages: deps.languages,
        );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await _controller.initialize();
    if (mounted) {
      setState(() {
        _ready = true;
      });
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Widget _languagePicker({
    required String label,
    required TranslatorLanguage value,
    required List<TranslatorLanguage> languages,
    required ValueChanged<TranslatorLanguage> onChanged,
  }) {
    return DropdownButtonFormField<TranslatorLanguage>(
      key: ValueKey(label),
      value: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
      items: languages
          .map(
            (language) => DropdownMenuItem<TranslatorLanguage>(
              value: language,
              child: Text(
                "${language.flag} ${AppLanguageController.instance.languageLabel(language.code, fallback: language.name)}",
              ),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value == null) {
          return;
        }
        onChanged(value);
      },
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: child,
    );
  }

  Widget _textPanel({
    required String title,
    required String text,
    required IconData icon,
    required Color color,
    required VoidCallback? onPlay,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              IconButton(
                onPressed: onPlay,
                icon: const Icon(Icons.volume_up_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            text.isEmpty ? "—" : text,
            style: TextStyle(
              fontSize: 16,
              color: text.isEmpty ? Colors.grey.shade600 : Colors.black87,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBanner(TranslatorState state) {
    final appLanguage = AppLanguageController.instance;
    final title = switch (state.micState) {
      TranslatorMicState.idle => appLanguage.tr('translator_ready'),
      TranslatorMicState.listening => appLanguage.tr('translator_listening'),
      TranslatorMicState.processing => appLanguage.tr('translator_processing_speech'),
      TranslatorMicState.translating => appLanguage.tr('translator_translating'),
      TranslatorMicState.speaking => appLanguage.tr('translator_playing'),
      TranslatorMicState.error => appLanguage.tr('translator_attention'),
    };
    final color = switch (state.micState) {
      TranslatorMicState.idle => Colors.green,
      TranslatorMicState.listening => Colors.blue,
      TranslatorMicState.processing => Colors.orange,
      TranslatorMicState.translating => Colors.orange,
      TranslatorMicState.speaking => Colors.purple,
      TranslatorMicState.error => Colors.red,
    };

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(Icons.fiber_manual_record_rounded, color: color, size: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (!state.isOnline)
            Text(
              appLanguage.tr('offline'),
              style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.red),
            ),
        ],
      ),
    );
  }

  Widget _micButton(TranslatorState state) {
    final appLanguage = AppLanguageController.instance;
    final buttonColor = switch (state.micState) {
      TranslatorMicState.idle => Globals.swatchColor,
      TranslatorMicState.listening => Colors.redAccent,
      TranslatorMicState.processing => Colors.orange,
      TranslatorMicState.translating => Colors.deepOrange,
      TranslatorMicState.speaking => Colors.purple,
      TranslatorMicState.error => Colors.red,
    };

    final label = switch (state.micState) {
      TranslatorMicState.idle => appLanguage.tr('hold_to_speak'),
      TranslatorMicState.listening => appLanguage.tr('translator_listening'),
      TranslatorMicState.processing => appLanguage.tr('processing'),
      TranslatorMicState.translating => appLanguage.tr('translator_translating'),
      TranslatorMicState.speaking => appLanguage.tr('speaking'),
      TranslatorMicState.error => appLanguage.tr('try_again'),
    };

    return GestureDetector(
      key: const Key("translatorMicButton"),
      onLongPressStart: state.isBusy ? null : (_) {
        _controller.startHoldToSpeak();
      },
      onLongPressEnd: state.micState == TranslatorMicState.listening
          ? (_) {
              _controller.stopHoldToSpeak();
            }
          : null,
      child: Container(
        width: 180,
        height: 180,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              buttonColor.withValues(alpha: 0.92),
              buttonColor.withValues(alpha: 0.72),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: buttonColor.withValues(alpha: 0.30),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (state.micState == TranslatorMicState.listening)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.white,
                  ),
                ),
              )
            else
              const Icon(Icons.mic_rounded, color: Colors.white, size: 56),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyItem(ConversationEntry entry) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    "${entry.sourceLanguage.toUpperCase()} → ${entry.targetLanguage.toUpperCase()}",
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: () => _controller.replayHistoryEntry(entry),
                  icon: const Icon(Icons.replay_rounded),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(entry.originalText, style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 8),
            Text(
              entry.translatedText,
              style: TextStyle(
                fontSize: 15,
                color: Globals.swatchColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _formatTimestamp(entry.timestamp),
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime value) {
    final day = value.day.toString().padLeft(2, "0");
    final month = value.month.toString().padLeft(2, "0");
    final year = value.year.toString();
    final hour = value.hour.toString().padLeft(2, "0");
    final minute = value.minute.toString().padLeft(2, "0");
    return "$day/$month/$year $hour:$minute";
  }

  @override
  Widget build(BuildContext context) {
    final appLanguage = AppLanguageController.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(appLanguage.tr('translator_title')),
        backgroundColor: Globals.swatchColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: appLanguage.tr('clear_history'),
            onPressed: _controller.clearHistory,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final state = _controller.state;
          return Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              image: DecorationImage(
                image: Image.asset("assets/images/bg.png").image,
                repeat: ImageRepeat.repeat,
                fit: BoxFit.none,
              ),
            ),
            child: _ready
                ? SafeArea(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        const SizedBox(height: 12),
                        _sectionCard(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _languagePicker(
                                        label: appLanguage.tr('your_language'),
                                        value: state.sourceLanguage,
                                        languages: _controller.languages,
                                        onChanged: (language) {
                                          _controller.setSourceLanguage(language);
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    IconButton(
                                      key: const Key("translatorSwapButton"),
                                      onPressed: _controller.swapLanguages,
                                      icon: const Icon(Icons.swap_horiz_rounded),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _languagePicker(
                                        label: appLanguage.tr('other_language'),
                                        value: state.targetLanguage,
                                        languages: _controller.languages,
                                        onChanged: (language) {
                                          _controller.setTargetLanguage(language);
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    appLanguage.tr('conversation_mode'),
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  subtitle: Text(appLanguage.tr('conversation_mode_subtitle')),
                                  value: state.conversationMode,
                                  onChanged: (value) {
                                    _controller.setConversationMode(value);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!state.isOnline)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.orange.withValues(alpha: 0.25)),
                            ),
                            child: const Text(
                              "Internet is unavailable. Translation will not run until the device reconnects.",
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        _statusBanner(state),
                        const SizedBox(height: 12),
                        Center(child: _micButton(state)),
                        const SizedBox(height: 18),
                        _sectionCard(
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: TextField(
                                  controller: TextEditingController(text: state.recognizedText)
                                    ..selection = TextSelection.collapsed(offset: state.recognizedText.length),
                                  enabled: !state.isBusy,
                                  minLines: 1,
                                  maxLines: 4,
                                  onChanged: _controller.updateRecognizedText,
                                  decoration: const InputDecoration(
                                    labelText: 'Recognized text — review before translating',
                                    prefixIcon: Icon(Icons.mic_none_rounded),
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              if (state.recognizedText.trim().isNotEmpty && state.translatedText.trim().isEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  child: SizedBox(width: double.infinity, child: FilledButton.icon(
                                    onPressed: state.isBusy ? null : _controller.translateRecognizedText,
                                    icon: const Icon(Icons.translate_rounded),
                                    label: const Text('Translate and play'),
                                  )),
                                ),
                              const Divider(height: 1),
                              _textPanel(
                                title: appLanguage.tr('translated_text'),
                                text: state.translatedText,
                                icon: Icons.translate_rounded,
                                color: Globals.swatchColor,
                                onPlay: state.translatedText.isEmpty
                                    ? null
                                    : _controller.replayLastTranslation,
                              ),
                            ],
                          ),
                        ),
                        if (state.errorMessage != null)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: Colors.red.withValues(alpha: 0.20)),
                            ),
                            child: Text(
                              state.errorMessage!,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        if (state.micState == TranslatorMicState.processing ||
                            state.micState == TranslatorMicState.translating)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: LinearProgressIndicator(),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  appLanguage.tr('conversation_history'),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.grey.shade900,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: state.history.isEmpty ? null : _controller.clearHistory,
                                child: Text(appLanguage.tr('clear')),
                              ),
                            ],
                          ),
                        ),
                        if (state.history.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: Text(
                             appLanguage.tr('recent_translations'),
                              style: TextStyle(color: Colors.grey.shade700),
                            ),
                          )
                        else
                          ...state.history.map(_historyItem),
                      ],
                    ),
                  )
                : Center(child: LoadingAnimation(30)),
          );
        },
      ),
    );
  }
}
