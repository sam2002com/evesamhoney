class ConversationEntry {
  final String originalText;
  final String translatedText;
  final String sourceLanguage;
  final String targetLanguage;
  final DateTime timestamp;

  const ConversationEntry({
    required this.originalText,
    required this.translatedText,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        "originalText": originalText,
        "translatedText": translatedText,
        "sourceLanguage": sourceLanguage,
        "targetLanguage": targetLanguage,
        "timestamp": timestamp.toIso8601String(),
      };

  factory ConversationEntry.fromJson(Map<String, dynamic> json) {
    return ConversationEntry(
      originalText: json["originalText"]?.toString() ?? "",
      translatedText: json["translatedText"]?.toString() ?? "",
      sourceLanguage: json["sourceLanguage"]?.toString() ?? "",
      targetLanguage: json["targetLanguage"]?.toString() ?? "",
      timestamp: DateTime.tryParse(json["timestamp"]?.toString() ?? "") ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
