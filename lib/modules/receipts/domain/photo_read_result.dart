import 'package:monatiza/modules/ai/ai.dart' show AiCategorySuggestion, AiUsage;
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';

/// Result of reading a receipt from a photo (T-09): the in-memory [draft] plus
/// the category the AI proposed for each line. Review and saving are T-10, so
/// [suggestions] is carried for that step; its `index` is the position of the
/// line in [ReceiptDraft.items].
class PhotoReadResult {
  const PhotoReadResult({
    required this.draft,
    required this.suggestions,
    required this.usage,
  });

  final ReceiptDraft draft;

  /// One suggestion per line, aligned by position (`index`) to [draft].items.
  final List<AiCategorySuggestion> suggestions;

  /// Token usage of the AI call, to record in `ai_usage` (RF-05.2).
  final AiUsage usage;
}
