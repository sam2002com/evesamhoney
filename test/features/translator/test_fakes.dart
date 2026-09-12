import 'dart:async';

import 'package:http/http.dart' as http;

import 'package:LaQuete/features/translator/models/conversation_entry.dart';
import 'package:LaQuete/features/translator/models/translator_language.dart';
import 'package:LaQuete/features/translator/services/connectivity_service.dart';
import 'package:LaQuete/features/translator/services/conversation_history_repository.dart';
import 'package:LaQuete/features/translator/services/speech_recognition_service.dart';
import 'package:LaQuete/features/translator/services/text_to_speech_service.dart';
import 'package:LaQuete/features/translator/services/translation_service.dart';

class FakeSpeechRecognitionService implements SpeechRecognitionService {
  bool permissionGranted = true;
  String? pendingText;
  final Completer<void> started = Completer<void>();
  final Completer<void> allowResult = Completer<void>();
  String lastLocaleId = "";

  @override
  Future<bool> requestPermission() async => permissionGranted;

  void completeWithText(String? text) {
    pendingText = text;
    if (!allowResult.isCompleted) {
      allowResult.complete();
    }
  }

  @override
  Future<String?> recognize({
    required String localeId,
    required void Function() onListeningStarted,
    required void Function(String recognizedText) onPartialResult,
    required void Function() onListeningEnded,
  }) async {
    lastLocaleId = localeId;
    onListeningStarted();
    if (!started.isCompleted) {
      started.complete();
    }
    await allowResult.future;
    onPartialResult(pendingText ?? "");
    onListeningEnded();
    return pendingText;
  }

  @override
  Future<void> stop() async {}
}

class FakeTranslationService implements TranslationService {
  final Map<String, String> translations;

  FakeTranslationService({Map<String, String>? translations})
      : translations = translations ??
            const {
              "Where is the nearest hotel?": "Hoteli iliyo karibu iko wapi?",
              "Hoteli iko karibu na kituo cha basi.": "The hotel is near the bus station.",
            };

  @override
  bool get isConfigured => true;

  @override
  Future<String> translate({
    required String text,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    return translations[text] ?? "[$targetLanguage] $text";
  }
}

class FakeTextToSpeechService implements TextToSpeechService {
  String spokenText = "";
  String localeId = "";

  @override
  Future<void> stop() async {}

  @override
  Future<void> speak({
    required String text,
    required String localeId,
  }) async {
    spokenText = text;
    this.localeId = localeId;
  }
}

class FakeConnectivityService implements ConnectivityService {
  bool online;

  FakeConnectivityService({this.online = true});

  @override
  Future<bool> hasInternetConnection() async => online;
}

class FakeHistoryRepository implements ConversationHistoryRepository {
  List<ConversationEntry> entries = <ConversationEntry>[];

  @override
  Future<void> clearHistory() async {
    entries = <ConversationEntry>[];
  }

  @override
  Future<List<ConversationEntry>> loadHistory() async => entries;

  @override
  Future<void> saveHistory(List<ConversationEntry> history) async {
    entries = history;
  }
}

class RecordingClient extends http.BaseClient {
  final Future<http.StreamedResponse> Function(http.BaseRequest request) onSend;

  RecordingClient(this.onSend);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return onSend(request);
  }
}

TranslatorLanguage english() => TranslatorLanguage.defaults.first;
TranslatorLanguage swahili() =>
    TranslatorLanguage.defaults.firstWhere((l) => l.code == 'sw');
