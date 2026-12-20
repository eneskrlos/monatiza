/// Errors raised by the AI module (RF-04/RF-05). In T-08 only controlled errors
/// are surfaced; the automatic switch to the no-AI mode is T-11.
sealed class AiException implements Exception {
  const AiException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The free-tier daily quota is exhausted (RF-05.4).
class AiQuotaExhaustedException extends AiException {
  const AiQuotaExhaustedException([super.message = 'AI quota exhausted.']);
}

/// The AI service could not be reached (no network, server error, …).
class AiUnavailableException extends AiException {
  const AiUnavailableException([super.message = 'AI service unavailable.']);
}

/// The model's response was missing, not valid JSON, or did not match the
/// expected shape / allowed categories (RF-04.8).
class AiInvalidResponseException extends AiException {
  const AiInvalidResponseException([super.message = 'Invalid AI response.']);
}

/// Firebase/Gemini is not configured on this build (no config files or App
/// Check), so the AI is disabled and the app stays in no-AI mode (D-50).
class AiNotConfiguredException extends AiException {
  const AiNotConfiguredException([super.message = 'AI is not configured.']);
}
