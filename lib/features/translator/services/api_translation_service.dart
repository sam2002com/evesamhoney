import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/translator_error.dart';
import 'translation_service.dart';
import 'translator_config.dart';

/// Calls the production PHP translation endpoint.
///
/// Endpoint: POST https://supersoko.co.ke/laquete_tours/appi/translate/translator.php
/// Request:  { "text": "...", "source": "en", "target": "sw" }
/// Response: { "success": true, "translatedText": "...", ... }
class ApiTranslationService implements TranslationService {
  final http.Client _client;
  final String apiUrl;
  final Duration timeout;
  final Map<String, String> _shortPhraseCache = <String, String>{};

  ApiTranslationService({
    http.Client? client,
    String? apiUrl,
    Duration? timeout,
  })  : _client = client ?? http.Client(),
        apiUrl = apiUrl ?? TranslatorConfig.translationApiUrl,
        timeout = timeout ??
            const Duration(seconds: TranslatorConfig.translationTimeoutSeconds);

  @override
  bool get isConfigured => true;

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    final normalized = text.trim();
    final cacheKey = '$sourceLanguage|$targetLanguage|$normalized';
    final cached = _shortPhraseCache[cacheKey];
    if (cached != null) return cached;
    if (normalized.length > 2000) {
      throw const TranslatorException(TranslatorErrorType.translationFailure, 'Please translate a shorter message.');
    }
    try {
      http.Response? response;
      for (var attempt = 0; attempt < 2; attempt++) {
        response = await _client
          .post(
            Uri.parse(apiUrl),
            headers: const {
              HttpHeaders.contentTypeHeader: "application/json; charset=utf-8",
            },
            body: jsonEncode({
              "text": text,
              "source": sourceLanguage,
              "target": targetLanguage,
            }),
          ).timeout(timeout);
        if (response.statusCode < 500 || attempt == 1) break;
      }

      final resolvedResponse = response!;
      final Map<String, dynamic>? decoded = _tryDecodeJson(resolvedResponse.body);

      if (decoded != null) {
        final unsupportedMessage = _unsupportedLanguageMessage(decoded);
        if (unsupportedMessage != null) {
          throw TranslatorException(
            TranslatorErrorType.unsupportedLanguage,
            unsupportedMessage,
          );
        }
      }

      if (resolvedResponse.statusCode == 429) {
        throw const TranslatorException(
          TranslatorErrorType.rateLimited,
          "Translation service rate limited the request.",
        );
      }

      if (resolvedResponse.statusCode < 200 || resolvedResponse.statusCode >= 300) {
        final message = decoded?["message"]?.toString() ??
            decoded?["error"]?.toString() ??
            "Translation server returned an error.";
        throw TranslatorException(
          TranslatorErrorType.translationFailure,
          message,
        );
      }

      if (decoded == null) {
        throw const TranslatorException(
          TranslatorErrorType.translationFailure,
          "Translation server returned an unexpected response.",
        );
      }

      final success = decoded["success"] as bool? ?? false;
      if (!success) {
        final message = decoded["message"]?.toString() ??
            decoded["error"]?.toString() ??
            "Translation failed.";
        if (message.toLowerCase().contains("unsupported") ||
            message.toLowerCase().contains("language")) {
          throw TranslatorException(
            TranslatorErrorType.unsupportedLanguage,
            message,
          );
        }
        throw TranslatorException(
          TranslatorErrorType.translationFailure,
          message,
        );
      }

      final translated = decoded["translatedText"]?.toString().trim() ?? "";
      if (translated.isEmpty) {
        throw const TranslatorException(
          TranslatorErrorType.translationFailure,
          "Translation server returned an empty result.",
        );
      }

      if (normalized.length <= 240 && _shortPhraseCache.length < 100) _shortPhraseCache[cacheKey] = translated;
      return translated;
    } on TranslatorException {
      rethrow;
    } on SocketException {
      throw const TranslatorException(
        TranslatorErrorType.internetUnavailable,
        "No internet connection.",
      );
    } on TimeoutException {
      throw const TranslatorException(
        TranslatorErrorType.timeout,
        "Translation timed out.",
      );
    } catch (_) {
      throw const TranslatorException(
        TranslatorErrorType.translationFailure,
        "Translation could not be completed.",
      );
    }
  }

  Map<String, dynamic>? _tryDecodeJson(String body) {
    try {
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  String? _unsupportedLanguageMessage(Map<String, dynamic> decoded) {
    final message =
        decoded["message"]?.toString() ?? decoded["error"]?.toString() ?? "";
    final normalized = message.toLowerCase();
    if (normalized.contains("unsupported") && normalized.contains("language")) {
      return message;
    }
    return null;
  }
}
