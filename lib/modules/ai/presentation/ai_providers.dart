import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/sync/sync_providers.dart';
import 'package:monatiza/modules/ai/data/ai_usage_recorder.dart';
import 'package:monatiza/modules/ai/data/firebase_ai_categorizer.dart';
import 'package:monatiza/modules/ai/data/firebase_ai_receipt_reader.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';
import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';
import 'package:monatiza/modules/ai/domain/ai_receipt_reader.dart';

/// Whether Firebase/Gemini is configured on this run. Overridden at startup
/// with the result of `bootstrapFirebase()` (default false → no-AI mode, D-50).
final firebaseReadyProvider = Provider<bool>((ref) => false);

/// The AI categorizer. When Firebase is not ready, a stub that reports the
/// AI as not configured (so callers fall back to the no-AI mode).
final aiCategorizerProvider = Provider<AiCategorizer>((ref) {
  if (!ref.watch(firebaseReadyProvider)) {
    return const UnconfiguredAiCategorizer();
  }
  return FirebaseAiCategorizer();
});

/// The AI receipt reader (photo path). When Firebase is not ready, a stub that
/// reports the AI as not configured (so callers fall back to the no-AI mode).
final aiReceiptReaderProvider = Provider<AiReceiptReader>((ref) {
  if (!ref.watch(firebaseReadyProvider)) {
    return const UnconfiguredAiReceiptReader();
  }
  return FirebaseAiReceiptReader();
});

/// Records AI calls in `ai_usage` (RF-05.2).
final aiUsageRecorderProvider = FutureProvider<AiUsageRecorder>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final clock = await ref.watch(hlcClockProvider.future);
  final deviceId = await ref.watch(deviceIdProvider.future);
  return AiUsageRecorder(database: db, clock: clock, deviceId: deviceId);
});

/// Stand-in categorizer used when Firebase is not configured.
class UnconfiguredAiCategorizer implements AiCategorizer {
  const UnconfiguredAiCategorizer();

  @override
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request) =>
      throw const AiNotConfiguredException();
}

/// Stand-in receipt reader used when Firebase is not configured.
class UnconfiguredAiReceiptReader implements AiReceiptReader {
  const UnconfiguredAiReceiptReader();

  @override
  Future<AiReceiptExtraction> readFromImage(AiReceiptImage image) =>
      throw const AiNotConfiguredException();
}
