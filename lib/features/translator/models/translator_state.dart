import 'conversation_entry.dart';
import 'translator_language.dart';

enum TranslatorMicState { idle, listening, processing, translating, speaking, error }

class TranslatorState {
  final TranslatorLanguage sourceLanguage;
  final TranslatorLanguage targetLanguage;
  final TranslatorMicState micState;
  final String recognizedText;
  final String translatedText;
  final String? errorMessage;
  final bool conversationMode;
  final bool isOnline;
  final List<ConversationEntry> history;

  const TranslatorState({
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.micState,
    required this.recognizedText,
    required this.translatedText,
    required this.errorMessage,
    required this.conversationMode,
    required this.isOnline,
    required this.history,
  });

  factory TranslatorState.initial({
    required TranslatorLanguage sourceLanguage,
    required TranslatorLanguage targetLanguage,
  }) {
    return TranslatorState(
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      micState: TranslatorMicState.idle,
      recognizedText: "",
      translatedText: "",
      errorMessage: null,
      conversationMode: false,
      isOnline: true,
      history: const [],
    );
  }

  TranslatorState copyWith({
    TranslatorLanguage? sourceLanguage,
    TranslatorLanguage? targetLanguage,
    TranslatorMicState? micState,
    String? recognizedText,
    String? translatedText,
    String? errorMessage,
    bool? conversationMode,
    bool? isOnline,
    List<ConversationEntry>? history,
  }) {
    return TranslatorState(
      sourceLanguage: sourceLanguage ?? this.sourceLanguage,
      targetLanguage: targetLanguage ?? this.targetLanguage,
      micState: micState ?? this.micState,
      recognizedText: recognizedText ?? this.recognizedText,
      translatedText: translatedText ?? this.translatedText,
      errorMessage: errorMessage,
      conversationMode: conversationMode ?? this.conversationMode,
      isOnline: isOnline ?? this.isOnline,
      history: history ?? this.history,
    );
  }

  bool get isBusy =>
      micState == TranslatorMicState.listening ||
      micState == TranslatorMicState.processing ||
      micState == TranslatorMicState.translating ||
      micState == TranslatorMicState.speaking;
}
