class TranslatorConfig {
  static const String translationApiKey =
      String.fromEnvironment("TRANSLATION_API_KEY", defaultValue: "");

  static const String translationApiBaseUrl = String.fromEnvironment(
    "TRANSLATION_API_BASE_URL",
    defaultValue: "https://translation.googleapis.com/language/translate/v2",
  );

  /// Production backend URL. Override at build time with
  ///   --dart-define=TRANSLATION_API_URL=https://...
  static const String translationApiUrl = String.fromEnvironment(
    "TRANSLATION_API_URL",
    defaultValue:
        "https://supersoko.co.ke/laquete_tours/appi/translate/translator.php",
  );

  static const int translationTimeoutSeconds = int.fromEnvironment(
    "TRANSLATION_TIMEOUT_SECONDS",
    defaultValue: 20,
  );
}
