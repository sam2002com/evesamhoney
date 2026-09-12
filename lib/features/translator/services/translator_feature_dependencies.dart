import '../models/translator_language.dart';
import 'api_translation_service.dart';
import 'connectivity_plus_service.dart';
import 'connectivity_service.dart';
import 'conversation_history_repository.dart';
import 'flutter_tts_service.dart';
import 'mock_translation_service.dart';
import 'package_speech_recognition_service.dart';
import 'shared_preferences_conversation_history_repository.dart';
import 'speech_recognition_service.dart';
import 'text_to_speech_service.dart';
import 'translation_service.dart';
import 'translator_config.dart';

class TranslatorFeatureDependencies {
  final SpeechRecognitionService speechRecognitionService;
  final TranslationService translationService;
  final TextToSpeechService textToSpeechService;
  final ConnectivityService connectivityService;
  final ConversationHistoryRepository historyRepository;
  final List<TranslatorLanguage> languages;

  const TranslatorFeatureDependencies({
    required this.speechRecognitionService,
    required this.translationService,
    required this.textToSpeechService,
    required this.connectivityService,
    required this.historyRepository,
    required this.languages,
  });

  factory TranslatorFeatureDependencies.production() {
    // Use the real API backend. Fall back to mock only when the URL is
    // overridden to empty (useful for offline development).
    final translationService = TranslatorConfig.translationApiUrl.trim().isEmpty
        ? MockTranslationService()
        : ApiTranslationService();

    return TranslatorFeatureDependencies(
      speechRecognitionService: PackageSpeechRecognitionService(),
      translationService: translationService,
      textToSpeechService: FlutterTextToSpeechService(),
      connectivityService: ConnectivityPlusService(),
      historyRepository: SharedPreferencesConversationHistoryRepository(),
      languages: TranslatorLanguage.defaults,
    );
  }
}
