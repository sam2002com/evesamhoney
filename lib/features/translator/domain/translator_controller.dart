import 'package:flutter/foundation.dart';

import '../models/conversation_entry.dart';
import '../models/translator_error.dart';
import '../models/translator_language.dart';
import '../models/translator_state.dart';
import '../services/connectivity_service.dart';
import '../services/conversation_history_repository.dart';
import '../services/speech_recognition_service.dart';
import '../services/text_to_speech_service.dart';
import '../services/translation_service.dart';

class TranslatorController extends ChangeNotifier {
  final SpeechRecognitionService speechRecognitionService;
  final TranslationService translationService;
  final TextToSpeechService textToSpeechService;
  final ConnectivityService connectivityService;
  final ConversationHistoryRepository historyRepository;
  final List<TranslatorLanguage> languages;

  TranslatorState _state;
  bool _initializing = false;

  TranslatorController({
    required this.speechRecognitionService,
    required this.translationService,
    required this.textToSpeechService,
    required this.connectivityService,
    required this.historyRepository,
    required this.languages,
  }) : _state = TranslatorState.initial(
          sourceLanguage: languages.firstWhere((language) => language.code == "en", orElse: () => languages.first),
          targetLanguage: languages.firstWhere((language) => language.code == "sw", orElse: () => languages.length > 1 ? languages[1] : languages.first),
        );

  TranslatorState get state => _state;

  bool get isInitializing => _initializing;

  Future<void> initialize() async {
    if (_initializing) {
      return;
    }
    _initializing = true;
    notifyListeners();
    try {
      final online = await connectivityService.hasInternetConnection();
      final history = await historyRepository.loadHistory();
      _state = _state.copyWith(
        isOnline: online,
        history: history,
        errorMessage: null,
      );
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  Future<void> refreshConnectivity() async {
    final online = await connectivityService.hasInternetConnection();
    _state = _state.copyWith(isOnline: online);
    notifyListeners();
  }

  Future<void> setSourceLanguage(TranslatorLanguage language) async {
    if (_state.isBusy) {
      _setError(const TranslatorException(TranslatorErrorType.busy, "Busy"));
      return;
    }
    if (language.code == _state.targetLanguage.code) {
      _state = _state.copyWith(
        sourceLanguage: language,
        targetLanguage: _state.sourceLanguage,
        errorMessage: null,
      );
    } else {
      _state = _state.copyWith(sourceLanguage: language, errorMessage: null);
    }
    notifyListeners();
  }

  Future<void> setTargetLanguage(TranslatorLanguage language) async {
    if (_state.isBusy) {
      _setError(const TranslatorException(TranslatorErrorType.busy, "Busy"));
      return;
    }
    if (language.code == _state.sourceLanguage.code) {
      _state = _state.copyWith(
        targetLanguage: language,
        sourceLanguage: _state.targetLanguage,
        errorMessage: null,
      );
    } else {
      _state = _state.copyWith(targetLanguage: language, errorMessage: null);
    }
    notifyListeners();
  }

  Future<void> swapLanguages() async {
    if (_state.isBusy) {
      _setError(const TranslatorException(TranslatorErrorType.busy, "Busy"));
      return;
    }
    _state = _state.copyWith(
      sourceLanguage: _state.targetLanguage,
      targetLanguage: _state.sourceLanguage,
      errorMessage: null,
    );
    notifyListeners();
  }

  Future<void> setConversationMode(bool enabled) async {
    if (_state.isBusy) {
      _setError(const TranslatorException(TranslatorErrorType.busy, "Busy"));
      return;
    }
    _state = _state.copyWith(conversationMode: enabled, errorMessage: null);
    notifyListeners();
  }

  Future<void> startHoldToSpeak() async {
    if (_state.micState == TranslatorMicState.speaking) {
      _setError(const TranslatorException(
        TranslatorErrorType.busy,
        "Wait for playback to finish.",
      ));
      return;
    }
    if (_state.micState == TranslatorMicState.listening ||
        _state.micState == TranslatorMicState.processing ||
        _state.micState == TranslatorMicState.translating) {
      _setError(const TranslatorException(
        TranslatorErrorType.busy,
        "Translation already in progress.",
      ));
      return;
    }
    final permissionGranted = await speechRecognitionService.requestPermission();
    if (!permissionGranted) {
      _setError(const TranslatorException(
        TranslatorErrorType.microphonePermissionDenied,
        "Microphone permission denied.",
      ));
      return;
    }

    _state = _state.copyWith(
      micState: TranslatorMicState.listening,
      errorMessage: null,
    );
    notifyListeners();

    try {
      final recognized = await speechRecognitionService.recognize(
        localeId: _state.sourceLanguage.locale,
        onListeningStarted: () {
          _state = _state.copyWith(micState: TranslatorMicState.listening, errorMessage: null);
          notifyListeners();
        },
        onPartialResult: (text) {
          _state = _state.copyWith(recognizedText: text, errorMessage: null);
          notifyListeners();
        },
        onListeningEnded: () {
          if (_state.micState == TranslatorMicState.listening) {
            _state = _state.copyWith(micState: TranslatorMicState.processing);
            notifyListeners();
          }
        },
      );

      if (recognized == null || recognized.trim().isEmpty) {
        _setError(const TranslatorException(
          TranslatorErrorType.noSpeechDetected,
          "No speech detected.",
        ));
        return;
      }

      _state = _state.copyWith(
        micState: TranslatorMicState.processing,
        recognizedText: recognized.trim(),
        errorMessage: null,
      );
      notifyListeners();
      // Speech recognition can mishear names, places and emergency details.
      // Show the transcript first; the traveller explicitly confirms it in UI.
      _state = _state.copyWith(micState: TranslatorMicState.idle);
      notifyListeners();
    } on TranslatorException catch (error) {
      _setError(error);
    } catch (_) {
      _setError(const TranslatorException(
        TranslatorErrorType.speechRecognitionFailure,
        "Speech recognition failed.",
      ));
    }
  }

  Future<void> translateRecognizedText() async {
    final text = _state.recognizedText.trim();
    if (text.isEmpty || _state.isBusy) return;
    await _translateAndSpeak(text);
  }

  void updateRecognizedText(String text) {
    if (_state.isBusy) return;
    _state = _state.copyWith(recognizedText: text, translatedText: '', errorMessage: null);
    notifyListeners();
  }

  Future<void> stopHoldToSpeak() async {
    if (_state.micState == TranslatorMicState.listening) {
      await speechRecognitionService.stop();
    }
  }

  Future<void> replayLastTranslation() async {
    if (_state.translatedText.trim().isEmpty) {
      return;
    }
    if (_state.micState == TranslatorMicState.listening ||
        _state.micState == TranslatorMicState.processing ||
        _state.micState == TranslatorMicState.translating) {
      _setError(const TranslatorException(
        TranslatorErrorType.busy,
        "Wait until the current translation finishes.",
      ));
      return;
    }
    await _speak(_state.translatedText, _state.targetLanguage.locale);
    _state = _state.copyWith(micState: TranslatorMicState.idle);
    notifyListeners();
  }

  Future<void> replayHistoryEntry(ConversationEntry entry) async {
    if (entry.translatedText.trim().isEmpty) {
      return;
    }
    final language = languages.firstWhere(
      (item) => item.code == entry.targetLanguage,
      orElse: () => _state.targetLanguage,
    );
    await _speak(entry.translatedText, language.locale);
    _state = _state.copyWith(micState: TranslatorMicState.idle);
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await historyRepository.clearHistory();
    _state = _state.copyWith(history: const []);
    notifyListeners();
  }

  Future<void> _translateAndSpeak(String text) async {
    if (!_state.isOnline && translationService.isConfigured) {
      _setError(const TranslatorException(
        TranslatorErrorType.internetUnavailable,
        "No internet connection.",
      ));
      return;
    }

    _state = _state.copyWith(micState: TranslatorMicState.translating, errorMessage: null);
    notifyListeners();

    try {
      final translated = await translationService.translate(
        text: text,
        sourceLanguage: _state.sourceLanguage.code,
        targetLanguage: _state.targetLanguage.code,
      );
      _state = _state.copyWith(
        recognizedText: text,
        translatedText: translated,
        micState: TranslatorMicState.speaking,
        errorMessage: null,
      );
      notifyListeners();

      final entry = ConversationEntry(
        originalText: text,
        translatedText: translated,
        sourceLanguage: _state.sourceLanguage.code,
        targetLanguage: _state.targetLanguage.code,
        timestamp: DateTime.now(),
      );
      final updatedHistory = [entry, ..._state.history];
      _state = _state.copyWith(history: updatedHistory);
      // Voice conversations remain in this session only. Persisting them in
      // plaintext device preferences is not appropriate by default.
      notifyListeners();

      await _speak(translated, _state.targetLanguage.locale);
      _state = _state.copyWith(micState: TranslatorMicState.idle);
      notifyListeners();
      if (_state.conversationMode) {
        await swapLanguages();
      }
    } on TranslatorException catch (error) {
      _setError(error);
    } catch (_) {
      _setError(const TranslatorException(
        TranslatorErrorType.translationFailure,
        "Translation failed.",
      ));
    }
  }

  Future<void> _speak(String text, String localeId) async {
    try {
      _state = _state.copyWith(micState: TranslatorMicState.speaking);
      notifyListeners();
      await textToSpeechService.speak(text: text, localeId: localeId);
    } on TranslatorException catch (error) {
      _setError(error);
      rethrow;
    } catch (_) {
      _setError(const TranslatorException(
        TranslatorErrorType.ttsFailure,
        "Text to speech failed.",
      ));
      rethrow;
    }
  }

  void _setError(TranslatorException error) {
    _state = _state.copyWith(
      micState: TranslatorMicState.error,
      errorMessage: friendlyTranslatorMessage(error),
    );
    notifyListeners();
  }
}
