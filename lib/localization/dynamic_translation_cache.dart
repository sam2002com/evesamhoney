import '../features/translator/services/api_translation_service.dart';
import 'app_language_controller.dart';

/// Translations for free text that comes out of the database.
///
/// [AppLanguageController.translateDerivedText] is a lookup in a hardcoded
/// phrase map, so it can only ever match strings someone anticipated. Package
/// descriptions, site details, activity names and traveller reviews are
/// arbitrary prose and never match, which is why they rendered in English
/// whatever language was selected.
///
/// This routes that text through the translation API instead, and caches the
/// result per language for the life of the session so the same description is
/// not re-translated every time a screen is opened.
///
/// Curated phrases still win: if the phrase map has an entry, that hand-written
/// translation is used in preference to machine output.
class DynamicTranslationCache {
  static final DynamicTranslationCache instance = DynamicTranslationCache._();
  DynamicTranslationCache._();

  final ApiTranslationService _service = ApiTranslationService();
  final Map<String, String> _cache = {};
  String _language = 'en';

  /// Translated text if we have it, the curated phrase if one exists, else the
  /// original. Never blocks - call [warm] first and rebuild when it completes.
  String get(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return value;
    }
    final curated = AppLanguageController.instance.translateDerivedText(trimmed);
    if (curated != trimmed) {
      return curated;
    }
    return _cache['${_language}|$trimmed'] ?? trimmed;
  }

  /// Translate anything in [values] not already cached.
  ///
  /// Returns true when something new landed, so the caller knows to rebuild.
  /// Requests run in small batches: one call per string adds up quickly on a
  /// list screen, and doing them strictly one after another left the page in
  /// English for several seconds.
  Future<bool> warm(Iterable<String> values) async {
    final lang = AppLanguageController.instance.languageCode;
    if (lang == 'en') {
      return false;
    }
    if (lang != _language) {
      _cache.clear();
      _language = lang;
    }

    final pending = <String>{};
    for (final raw in values) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      // Pure numbers, dates and times carry no words to translate.
      if (RegExp(r'^[\d\s:./-]+$').hasMatch(trimmed)) continue;
      // A curated phrase needs no machine translation.
      if (AppLanguageController.instance.translateDerivedText(trimmed) != trimmed) continue;
      if (_cache.containsKey('$lang|$trimmed')) continue;
      pending.add(trimmed);
    }
    if (pending.isEmpty) {
      return false;
    }

    final queue = pending.toList();
    var changed = false;
    const batchSize = 6;

    for (var i = 0; i < queue.length; i += batchSize) {
      final batch = queue.skip(i).take(batchSize).toList();
      final results = await Future.wait(
        batch.map((value) async {
          try {
            final translated = await _service.translate(
              text: value,
              sourceLanguage: 'en',
              targetLanguage: lang,
            );
            return MapEntry(value, translated);
          } catch (_) {
            // Fall back to the original so a failure is cached as "no change"
            // rather than retried on every rebuild.
            return MapEntry(value, value);
          }
        }),
      );

      // A language switch mid-flight supersedes this run.
      if (AppLanguageController.instance.languageCode != lang) {
        return changed;
      }
      for (final entry in results) {
        _cache['$lang|${entry.key}'] = entry.value;
      }
      changed = true;
    }

    return changed;
  }

  /// Drop everything, e.g. on logout.
  void clear() {
    _cache.clear();
    _language = AppLanguageController.instance.languageCode;
  }
}
