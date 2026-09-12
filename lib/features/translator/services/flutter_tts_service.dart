import 'package:flutter_tts/flutter_tts.dart';

import '../models/translator_error.dart';
import 'text_to_speech_service.dart';

class FlutterTextToSpeechService implements TextToSpeechService {
  final FlutterTts _tts;

  FlutterTextToSpeechService({FlutterTts? tts}) : _tts = tts ?? FlutterTts() {
    _tts.awaitSpeakCompletion(true);
  }

  @override
  Future<void> stop() => _tts.stop();

  @override
  Future<void> speak({
    required String text,
    required String localeId,
  }) async {
    if (text.trim().isEmpty) {
      throw const TranslatorException(
        TranslatorErrorType.ttsFailure,
        "Nothing to speak.",
      );
    }
    try {
      await _tts.stop();
      final result = await _tts.setLanguage(localeId);
      if (result == false) {
        throw const TranslatorException(
          TranslatorErrorType.unsupportedLanguage,
          "The selected language is not available.",
        );
      }
      await _tts.speak(text);
    } catch (_) {
      throw const TranslatorException(
        TranslatorErrorType.ttsFailure,
        "Translated speech could not be played.",
      );
    }
  }
}
