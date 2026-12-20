import 'package:firebase_ai/firebase_ai.dart';

import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';

/// Maps a raw error from firebase_ai to a controlled [AiException] (RF-04.8).
/// Quota exhaustion is distinguished so T-11 can switch to the no-AI mode.
AiException mapAiError(Object error) {
  if (error is AiException) return error;
  if (error is QuotaExceeded) {
    return AiQuotaExhaustedException(error.message);
  }
  if (error is InvalidApiKey || error is ServiceApiNotEnabled) {
    return AiNotConfiguredException(error.toString());
  }
  if (error is FirebaseAIException) {
    return AiUnavailableException(error.message);
  }
  return AiUnavailableException(error.toString());
}
