abstract class TextToSpeechService {
  Future<void> stop();

  Future<void> speak({
    required String text,
    required String localeId,
  });
}
