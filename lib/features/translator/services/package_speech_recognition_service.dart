import 'dart:async';

import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../models/translator_error.dart';
import 'speech_recognition_service.dart';

class PackageSpeechRecognitionService implements SpeechRecognitionService {
  final SpeechToText _speechToText;

  PackageSpeechRecognitionService({SpeechToText? speechToText})
      : _speechToText = speechToText ?? SpeechToText();

  @override
  Future<bool> requestPermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) {
      return true;
    }
    final result = await Permission.microphone.request();
    return result.isGranted;
  }

  @override
  Future<String?> recognize({
    required String localeId,
    required void Function() onListeningStarted,
    required void Function(String recognizedText) onPartialResult,
    required void Function() onListeningEnded,
  }) async {
    final completer = Completer<String?>();
    var latestText = "";

    final available = await _speechToText.initialize(
      onStatus: (status) {
        if (status == "listening") {
          onListeningStarted();
        }
        if (status == "done" || status == "notListening") {
          onListeningEnded();
          if (!completer.isCompleted) {
            completer.complete(latestText.trim().isEmpty ? null : latestText.trim());
          }
        }
      },
      onError: (error) {
        onListeningEnded();
        if (!completer.isCompleted) {
          completer.completeError(
            TranslatorException(
              TranslatorErrorType.speechRecognitionFailure,
              error.errorMsg.isEmpty
                  ? "Speech recognition failed."
                  : error.errorMsg,
            ),
          );
        }
      },
    );

    if (!available) {
      throw const TranslatorException(
        TranslatorErrorType.noMicrophone,
        "Speech recognition is unavailable.",
      );
    }

    _speechToText.listen(
      onResult: (result) {
        latestText = result.recognizedWords;
        onPartialResult(latestText.trim());
        if (result.finalResult && !completer.isCompleted) {
          completer.complete(latestText.trim().isEmpty ? null : latestText.trim());
        }
      },
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 2),
        partialResults: true,
        cancelOnError: true,
      ),
    );

    return completer.future.timeout(const Duration(seconds: 35), onTimeout: () async {
      await _speechToText.stop();
      onListeningEnded();
      return latestText.trim().isEmpty ? null : latestText.trim();
    });
  }

  @override
  Future<void> stop() => _speechToText.stop();
}
