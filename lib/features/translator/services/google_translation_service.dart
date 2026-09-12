import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/translator_error.dart';
import 'translator_config.dart';
import 'translation_service.dart';

class GoogleCloudTranslationService implements TranslationService {
  final http.Client _client;
  final String apiKey;
  final String baseUrl;
  final Duration timeout;

  GoogleCloudTranslationService({
    http.Client? client,
    required this.apiKey,
    String? baseUrl,
    Duration? timeout,
  })  : _client = client ?? http.Client(),
        baseUrl = baseUrl ?? TranslatorConfig.translationApiBaseUrl,
        timeout = timeout ?? const Duration(seconds: TranslatorConfig.translationTimeoutSeconds);

  @override
  bool get isConfigured => apiKey.trim().isNotEmpty;

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    if (!isConfigured) {
      throw const TranslatorException(
        TranslatorErrorType.translationFailure,
        "Translation API is not configured.",
      );
    }

    try {
      final uri = Uri.parse(baseUrl).replace(queryParameters: {
        "key": apiKey,
      });
      final response = await _client
          .post(
            uri,
            headers: const {
              HttpHeaders.contentTypeHeader: "application/json; charset=utf-8",
            },
            body: jsonEncode({
              "q": text,
              "source": sourceLanguage,
              "target": targetLanguage,
              "format": "text",
            }),
          )
          .timeout(timeout);

      if (response.statusCode == 429) {
        throw const TranslatorException(
          TranslatorErrorType.rateLimited,
          "Translation service rate limited the request.",
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const TranslatorException(
          TranslatorErrorType.translationFailure,
          "Translation service returned an error.",
        );
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final data = decoded["data"] as Map<String, dynamic>? ?? const {};
      final translations = data["translations"] as List? ?? const [];
      if (translations.isEmpty) {
        throw const TranslatorException(
          TranslatorErrorType.translationFailure,
          "Translation service returned no result.",
        );
      }
      return translations.first["translatedText"]?.toString() ?? "";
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
    }
  }
}
