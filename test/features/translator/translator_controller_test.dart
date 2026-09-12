import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:LaQuete/features/translator/domain/translator_controller.dart';
import 'package:LaQuete/features/translator/models/translator_error.dart';
import 'package:LaQuete/features/translator/models/translator_state.dart';
import 'package:LaQuete/features/translator/services/api_translation_service.dart';
import 'package:LaQuete/features/translator/services/google_translation_service.dart';
import 'package:LaQuete/features/translator/services/mock_translation_service.dart';

import 'test_fakes.dart';

TranslatorController buildController({
  required FakeSpeechRecognitionService speech,
  required FakeTranslationService translation,
  required FakeTextToSpeechService tts,
  required FakeConnectivityService connectivity,
  required FakeHistoryRepository history,
}) {
  return TranslatorController(
    speechRecognitionService: speech,
    translationService: translation,
    textToSpeechService: tts,
    connectivityService: connectivity,
    historyRepository: history,
    languages: [english(), swahili()],
  );
}

void main() {
  test('swaps languages', () async {
    final controller = buildController(
      speech: FakeSpeechRecognitionService(),
      translation: FakeTranslationService(),
      tts: FakeTextToSpeechService(),
      connectivity: FakeConnectivityService(),
      history: FakeHistoryRepository(),
    );

    await controller.swapLanguages();

    expect(controller.state.sourceLanguage.code, 'sw');
    expect(controller.state.targetLanguage.code, 'en');
  });

  test('translates, speaks, saves history, and swaps in conversation mode', () async {
    final speech = FakeSpeechRecognitionService();
    final translation = FakeTranslationService();
    final tts = FakeTextToSpeechService();
    final controller = buildController(
      speech: speech,
      translation: translation,
      tts: tts,
      connectivity: FakeConnectivityService(),
      history: FakeHistoryRepository(),
    );

    await controller.initialize();
    await controller.setConversationMode(true);

    final future = controller.startHoldToSpeak();
    await speech.started.future;
    speech.completeWithText('Where is the nearest hotel?');
    await future;

    expect(controller.state.micState, TranslatorMicState.idle);
    expect(controller.state.recognizedText, 'Where is the nearest hotel?');
    expect(controller.state.translatedText, 'Hoteli iliyo karibu iko wapi?');
    expect(tts.spokenText, 'Hoteli iliyo karibu iko wapi?');
    expect(tts.localeId, 'sw-KE');
    expect(controller.state.history, hasLength(1));
    expect(controller.state.sourceLanguage.code, 'sw');
    expect(controller.state.targetLanguage.code, 'en');
  });

  test('shows a friendly error when no speech is detected', () async {
    final speech = FakeSpeechRecognitionService();
    final controller = buildController(
      speech: speech,
      translation: FakeTranslationService(),
      tts: FakeTextToSpeechService(),
      connectivity: FakeConnectivityService(),
      history: FakeHistoryRepository(),
    );

    final future = controller.startHoldToSpeak();
    await speech.started.future;
    speech.completeWithText(null);
    await future;

    expect(controller.state.micState, TranslatorMicState.error);
    expect(controller.state.errorMessage, contains('No speech was detected'));
  });

  test('cloud translation service posts the right payload', () async {
    String? body;
    final client = MockClient((request) async {
      body = request.body;
      expect(request.url.host, 'translation.googleapis.com');
      expect(request.url.queryParameters['key'], 'api-key');
      return http.Response(
        jsonEncode({
          'data': {
            'translations': [
              {'translatedText': 'Hoteli iko wapi?'}
            ]
          }
        }),
        200,
      );
    });

    final service = GoogleCloudTranslationService(
      client: client,
      apiKey: 'api-key',
    );

    final translated = await service.translate(
      text: 'Where is the hotel?',
      sourceLanguage: 'en',
      targetLanguage: 'sw',
    );

    expect(translated, 'Hoteli iko wapi?');
    expect(body, isNotNull);
    expect(body!, contains('"q":"Where is the hotel?"'));
    expect(body!, contains('"source":"en"'));
    expect(body!, contains('"target":"sw"'));
  });

  test('mock translation service keeps development usable', () async {
    final service = MockTranslationService();
    expect(service.isConfigured, isFalse);
    final translated = await service.translate(
      text: 'Good morning',
      sourceLanguage: 'en',
      targetLanguage: 'sw',
    );
    expect(translated, isNotEmpty);
  });

  // ── ApiTranslationService ────────────────────────────────────────────────

  test('api translation service posts correct JSON and parses translatedText',
      () async {
    final client = MockClient((request) async {
      expect(request.url.toString(),
          'https://supersoko.co.ke/laquete_tours/appi/translate/translator.php');
      expect(request.method, 'POST');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['text'], 'Where is the hotel?');
      expect(body['source'], 'en');
      expect(body['target'], 'sw');
      return http.Response(
        jsonEncode({
          'success': true,
          'source': 'en',
          'target': 'sw',
          'originalText': 'Where is the hotel?',
          'translatedText': 'Hoteli iko wapi?',
        }),
        200,
      );
    });

    final service = ApiTranslationService(client: client);
    final result = await service.translate(
      text: 'Where is the hotel?',
      sourceLanguage: 'en',
      targetLanguage: 'sw',
    );

    expect(result, 'Hoteli iko wapi?');
    expect(service.isConfigured, isTrue);
  });

  test('api translation service allows newly supported backend languages',
      () async {
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['source'], 'en');
      expect(body['target'], 'fr');
      return http.Response(
        jsonEncode({
          'success': true,
          'source': 'en',
          'target': 'fr',
          'originalText': 'Hello',
          'translatedText': 'Bonjour',
        }),
        200,
      );
    });

    final service = ApiTranslationService(client: client);
    final result = await service.translate(
      text: 'Hello',
      sourceLanguage: 'en',
      targetLanguage: 'fr',
    );

    expect(result, 'Bonjour');
  });

  test('api translation service throws translationFailure when success=false',
      () async {
    final client = MockClient((_) async => http.Response(
          jsonEncode({'success': false, 'message': 'Translation failed'}),
          200,
        ));

    final service = ApiTranslationService(client: client);
    expect(
      () => service.translate(text: 'Hi', sourceLanguage: 'en', targetLanguage: 'sw'),
      throwsA(predicate<TranslatorException>(
          (e) => e.type == TranslatorErrorType.translationFailure)),
    );
  });

  test('api translation service throws unsupportedLanguage for language error',
      () async {
    final client = MockClient((_) async => http.Response(
          jsonEncode({'success': false, 'message': 'Unsupported language pair'}),
          200,
        ));

    final service = ApiTranslationService(client: client);
    expect(
      () => service.translate(text: 'Hi', sourceLanguage: 'en', targetLanguage: 'xx'),
      throwsA(predicate<TranslatorException>(
          (e) => e.type == TranslatorErrorType.unsupportedLanguage)),
    );
  });

  test('api translation service throws rateLimited on HTTP 429', () async {
    final client = MockClient((_) async => http.Response('', 429));

    final service = ApiTranslationService(client: client);
    expect(
      () => service.translate(text: 'Hi', sourceLanguage: 'en', targetLanguage: 'sw'),
      throwsA(predicate<TranslatorException>(
          (e) => e.type == TranslatorErrorType.rateLimited)),
    );
  });

  test('api translation service throws translationFailure on invalid JSON',
      () async {
    final client = MockClient((_) async => http.Response('not-json', 200));

    final service = ApiTranslationService(client: client);
    expect(
      () => service.translate(text: 'Hi', sourceLanguage: 'en', targetLanguage: 'sw'),
      throwsA(predicate<TranslatorException>(
          (e) => e.type == TranslatorErrorType.translationFailure)),
    );
  });

  test('api translation service throws timeout on request timeout', () async {
    final client = MockClient((_) async {
      await Future.delayed(const Duration(seconds: 2));
      return http.Response('', 200);
    });

    final service = ApiTranslationService(
      client: client,
      timeout: const Duration(milliseconds: 50),
    );
    expect(
      () => service.translate(text: 'Hi', sourceLanguage: 'en', targetLanguage: 'sw'),
      throwsA(predicate<TranslatorException>(
          (e) => e.type == TranslatorErrorType.timeout)),
    );
  });
}
