import 'app_language_controller.dart';

/// Free text from the database, shown as the curated phrase when one exists
/// and otherwise as-is. There is no machine-translation backend yet.
class DynamicTranslationCache {
  static final DynamicTranslationCache instance = DynamicTranslationCache._();
  DynamicTranslationCache._();

  String get(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return value;
    final curated = AppLanguageController.instance.translateDerivedText(trimmed);
    return curated != trimmed ? curated : trimmed;
  }

  /// Always false: nothing is fetched, so callers never need to rebuild.
  Future<bool> warm(Iterable<String> values) async => false;

  void clear() {}
}
