import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:LaQuete/features/translator/domain/translator_controller.dart';
import 'package:LaQuete/features/translator/presentation/translator_screen.dart';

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
  testWidgets('renders translator screen with required UI elements', (tester) async {
    final controller = buildController(
      speech: FakeSpeechRecognitionService(),
      translation: FakeTranslationService(),
      tts: FakeTextToSpeechService(),
      connectivity: FakeConnectivityService(),
      history: FakeHistoryRepository(),
    );

    await tester.pumpWidget(MaterialApp(home: TranslatorScreen(controller: controller)));
    await tester.pumpAndSettle();

    expect(find.text('Tourist Voice Translator'), findsOneWidget);
    expect(find.text('Conversation Mode'), findsOneWidget);
    expect(find.text('Hold to speak'), findsOneWidget);

    // Verify initial language state via the controller (dropdown UI tested via controller tests)
    expect(controller.state.sourceLanguage.code, 'en');
    expect(controller.state.targetLanguage.code, 'sw');

    // Verify language swap updates state correctly
    await controller.swapLanguages();
    expect(controller.state.sourceLanguage.code, 'sw');
    expect(controller.state.targetLanguage.code, 'en');
  });

  testWidgets('shows listening state, translation result, and history', (tester) async {
    final speech = FakeSpeechRecognitionService();
    final translation = FakeTranslationService();
    final tts = FakeTextToSpeechService();
    final history = FakeHistoryRepository();
    final controller = buildController(
      speech: speech,
      translation: translation,
      tts: tts,
      connectivity: FakeConnectivityService(),
      history: history,
    );

    await tester.pumpWidget(MaterialApp(home: TranslatorScreen(controller: controller)));
    await tester.pumpAndSettle();

    await tester.longPress(find.byKey(const Key('translatorMicButton')));
    await tester.pump();
    expect(find.text('Listening...'), findsAtLeastNWidgets(1));

    speech.completeWithText('Where is the nearest hotel?');
    await tester.pumpAndSettle();

    expect(find.text('Hoteli iliyo karibu iko wapi?'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Conversation history'), 200);
    expect(find.text('Conversation history'), findsOneWidget);
    expect(find.text('Where is the nearest hotel?'), findsOneWidget);
    expect(find.text('Hoteli iliyo karibu iko wapi?'), findsWidgets);
    expect(tts.spokenText, 'Hoteli iliyo karibu iko wapi?');
    expect(controller.state.history, hasLength(1));

    await controller.clearHistory();
    await tester.pumpAndSettle();
    expect(controller.state.history, isEmpty);
  });
}
