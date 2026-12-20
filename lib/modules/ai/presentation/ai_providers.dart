import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/sync/sync_providers.dart';
import 'package:monatiza/modules/ai/data/ai_gate.dart';
import 'package:monatiza/modules/ai/data/ai_usage_counter.dart';
import 'package:monatiza/modules/ai/data/ai_usage_recorder.dart';
import 'package:monatiza/modules/ai/data/firebase_ai_categorizer.dart';
import 'package:monatiza/modules/ai/data/firebase_ai_receipt_reader.dart';
import 'package:monatiza/modules/ai/data/secure_ai_manual_switch.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';
import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';
import 'package:monatiza/modules/ai/domain/ai_manual_switch.dart';
import 'package:monatiza/modules/ai/domain/ai_quota.dart';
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

/// Counts today's AI requests from `ai_usage` (RF-05.1).
final aiUsageCounterProvider = Provider<AiUsageCounter>((ref) {
  return AiUsageCounter(ref.watch(appDatabaseProvider));
});

/// The manual no-AI switch, persisted in secure storage (RF-05.5).
final aiManualSwitchProvider = Provider<AiManualSwitch>((ref) {
  return SecureAiManualSwitch();
});

/// Decides whether to use the AI right now (RF-05.3/05.4/05.5).
final aiGateProvider = Provider<AiGate>((ref) {
  return AiGate(
    counter: ref.watch(aiUsageCounterProvider),
    manualSwitch: ref.watch(aiManualSwitchProvider),
  );
});

/// Current AI availability + quota snapshot, for the indicator and the readers.
/// Invalidate it after toggling the manual switch or recording a usage row.
final aiAvailabilityProvider = FutureProvider<AiAvailability>((ref) {
  return ref.watch(aiGateProvider).evaluate();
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
