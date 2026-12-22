import 'package:monatiza/modules/ai/data/ai_usage_recorder.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';
import 'package:monatiza/modules/ai/domain/ai_receipt_reader.dart';

/// Decorators that record each successful Gemini call in `ai_usage` (RF-05.2).
///
/// The real categorizer/reader already return the token usage; these wrappers
/// are the single place that persists it, so both the QR-text path and the
/// photo path count toward the daily quota. A failed call throws before any
/// row is written (a rejected request does not consume the quota).
/// [onRecorded] lets the provider refresh the quota indicator after a write.

class RecordingAiCategorizer implements AiCategorizer {
  RecordingAiCategorizer(this._inner, this._recorder, {this.onRecorded});

  final AiCategorizer _inner;
  final AiUsageRecorder _recorder;
  final void Function()? onRecorded;

  @override
  Future<AiCategorizationResult> categorize(
    AiCategorizationRequest request,
  ) async {
    final result = await _inner.categorize(request);
    await _recorder.record(result.usage);
    onRecorded?.call();
    return result;
  }
}

class RecordingAiReceiptReader implements AiReceiptReader {
  RecordingAiReceiptReader(this._inner, this._recorder, {this.onRecorded});

  final AiReceiptReader _inner;
  final AiUsageRecorder _recorder;
  final void Function()? onRecorded;

  @override
  Future<AiReceiptExtraction> readFromImage(AiReceiptImage image) async {
    final extraction = await _inner.readFromImage(image);
    await _recorder.record(extraction.usage);
    onRecorded?.call();
    return extraction;
  }
}
