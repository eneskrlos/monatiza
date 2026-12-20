import 'dart:typed_data';

import 'package:monatiza/modules/ai/domain/ai_categorizer.dart' show AiUsage;

/// Reads a full receipt draft from a photo with Gemini (RF-04, photo path of
/// RF-01.3). One call both extracts the data and proposes a category per item,
/// following the schema of plan.md §6.
///
/// The interface lives in `domain/` so the provider (today Gemini via Firebase
/// AI Logic) can be swapped later without touching callers (RF-04.11, D-25).
/// Throws an [AiException] subclass on failure (quota, unavailable, invalid
/// response, not configured).
abstract interface class AiReceiptReader {
  Future<AiReceiptExtraction> readFromImage(AiReceiptImage image);
}

/// A receipt photo to extract, plus the active leaf categories (pt_BR) the
/// model may choose from (RF-03.4/RF-04.4). Only the image is sent to the
/// network (RF-04.9); never any data from the local database.
class AiReceiptImage {
  const AiReceiptImage({
    required this.bytes,
    required this.leafCategories,
    this.mimeType = 'image/jpeg',
  });

  /// Reduced image bytes (RF-04.6); EXIF/GPS already stripped (D-54).
  final Uint8List bytes;

  /// MIME type of [bytes].
  final String mimeType;

  /// Active leaf category names the model may choose from.
  final List<String> leafCategories;
}

/// One product line extracted from a photo, with its proposed category.
class AiReceiptItem {
  const AiReceiptItem({
    required this.description,
    required this.quantity,
    required this.unit,
    required this.unitPriceCents,
    required this.totalPriceCents,
    required this.category,
    this.code,
    this.suggestedNewCategory,
  });

  /// Product code, when printed; null otherwise.
  final String? code;

  final String description;

  /// Quantity (fractional for weighed products).
  final double quantity;

  /// Normalized unit: one of `UN`, `KG`, `L`, `OTHER`.
  final String unit;

  final int unitPriceCents;

  /// Line total in cents; negative for a discount line.
  final int totalPriceCents;

  /// A leaf category name, or the reserved "Sem categoria".
  final String category;

  /// Proposed new category name when [category] is "Sem categoria"; null
  /// otherwise (D-49).
  final String? suggestedNewCategory;
}

/// The full result of a photo extraction: the receipt fields (plan.md §6), the
/// line items with proposed categories, and the token usage.
class AiReceiptExtraction {
  const AiReceiptExtraction({
    required this.items,
    required this.totalCents,
    required this.issuedAt,
    required this.usage,
    this.merchant,
    this.cnpj,
    this.accessKey,
    this.paymentMethod,
    this.currency,
  });

  final String? merchant;
  final String? cnpj;

  /// 44-digit NFC-e access key (digits only), when present.
  final String? accessKey;

  /// ISO 8601 emission date-time with offset (`-03:00`, D-32/decision #5).
  final String issuedAt;

  final String? paymentMethod;
  final String? currency;

  /// Amount to pay, in integer cents.
  final int totalCents;

  final List<AiReceiptItem> items;

  final AiUsage usage;
}
