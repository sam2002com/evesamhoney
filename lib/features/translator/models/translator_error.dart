enum TranslatorErrorType {
  microphonePermissionDenied,
  noMicrophone,
  speechRecognitionFailure,
  noSpeechDetected,
  internetUnavailable,
  translationFailure,
  ttsFailure,
  unsupportedLanguage,
  timeout,
  rateLimited,
  busy,
  unknown,
}

class TranslatorException implements Exception {
  final TranslatorErrorType type;
  final String message;

  const TranslatorException(this.type, this.message);

  @override
  String toString() => message;
}

String friendlyTranslatorMessage(TranslatorException error) {
  switch (error.type) {
    case TranslatorErrorType.microphonePermissionDenied:
      return "Microphone access is needed to translate speech.";
    case TranslatorErrorType.noMicrophone:
      return "No microphone was found on this device.";
    case TranslatorErrorType.speechRecognitionFailure:
      return "Speech recognition could not start.";
    case TranslatorErrorType.noSpeechDetected:
      return "No speech was detected. Please try again.";
    case TranslatorErrorType.internetUnavailable:
      return "Internet is unavailable. Translation needs a connection.";
    case TranslatorErrorType.translationFailure:
      return "Translation could not be completed.";
    case TranslatorErrorType.ttsFailure:
      return "The translated speech could not be played.";
    case TranslatorErrorType.unsupportedLanguage:
      return "That language is not supported by the translation service yet.";
    case TranslatorErrorType.timeout:
      return "The request took too long. Please try again.";
    case TranslatorErrorType.rateLimited:
      return "Too many requests. Please wait and try again.";
    case TranslatorErrorType.busy:
      return "Please wait until the current translation finishes.";
    case TranslatorErrorType.unknown:
      return "Something went wrong. Please try again.";
  }
}
