abstract class SpeechRecognitionService {
  Future<bool> requestPermission();

  Future<String?> recognize({
    required String localeId,
    required void Function() onListeningStarted,
    required void Function(String recognizedText) onPartialResult,
    required void Function() onListeningEnded,
  });

  Future<void> stop();
}
