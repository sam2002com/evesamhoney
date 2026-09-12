import 'translation_service.dart';

class MockTranslationService implements TranslationService {
  static const Map<String, String> _enToSw = {
    "Where is the nearest hotel?": "Hoteli iliyo karibu iko wapi?",
    "The hotel is near the bus station.": "Hoteli iko karibu na kituo cha basi.",
    "Good morning": "Habari za asubuhi",
    "Thank you": "Asante",
  };

  static const Map<String, String> _swToEn = {
    "Hoteli iliyo karibu iko wapi?": "Where is the nearest hotel?",
    "Hoteli iko karibu na kituo cha basi.": "The hotel is near the bus station.",
    "Habari za asubuhi": "Good morning",
    "Asante": "Thank you",
  };

  @override
  bool get isConfigured => false;

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    if (sourceLanguage == targetLanguage) {
      return text;
    }
    final normalized = text.trim();
    if (sourceLanguage == "en" && targetLanguage == "sw") {
      return _enToSw[normalized] ?? "[$targetLanguage] $text";
    }
    if (sourceLanguage == "sw" && targetLanguage == "en") {
      return _swToEn[normalized] ?? "[$targetLanguage] $text";
    }
    return "[$targetLanguage] $text";
  }
}
