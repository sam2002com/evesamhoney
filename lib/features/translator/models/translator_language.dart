class TranslatorLanguage {
  final String code;
  final String name;
  final String locale;
  final String flag;

  const TranslatorLanguage({
    required this.code,
    required this.name,
    required this.locale,
    required this.flag,
  });

  static const english = TranslatorLanguage(
    code: "en",
    name: "English",
    locale: "en-US",
    flag: "🇬🇧",
  );

  static const swahili = TranslatorLanguage(
    code: "sw",
    name: "Kiswahili",
    locale: "sw-KE",
    flag: "🇰🇪",
  );

  static const german = TranslatorLanguage(
    code: "de",
    name: "German",
    locale: "de-DE",
    flag: "🇩🇪",
  );

  static const chinese = TranslatorLanguage(
    code: "zh",
    name: "Chinese",
    locale: "zh-CN",
    flag: "🇨🇳",
  );

  static const french = TranslatorLanguage(
    code: "fr",
    name: "French",
    locale: "fr-FR",
    flag: "🇫🇷",
  );

  static const arabic = TranslatorLanguage(
    code: "ar",
    name: "Arabic",
    locale: "ar-SA",
    flag: "🇸🇦",
  );

  static const spanish = TranslatorLanguage(
    code: "es",
    name: "Spanish",
    locale: "es-ES",
    flag: "🇪🇸",
  );

  static const List<TranslatorLanguage> defaults = [
    english,
    swahili,
    german,
    chinese,
    french,
    arabic,
    spanish,
  ];
}
