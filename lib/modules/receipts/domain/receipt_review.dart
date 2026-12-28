/// Review models for a receipt before it is saved (RF-02, T-10).
///
/// A [ReceiptItemReview] is one editable line on the review screen: the data
/// read from the ticket plus the proposed category and where that proposal came
/// from. [ConfirmedReceipt] is what the repository persists once the user
/// confirms.
library;

import 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart'
    show TotalSource;

export 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart'
    show TotalSource;

/// Where a line's category came from (`receipt_item.category_source`, RF-05.7).
enum CategorySource {
  /// From `product_catalog` (this product was categorized before).
  app('APP'),

  /// Kept from the AI suggestion.
  ai('AI'),

  /// Chosen or created by the user.
  user('USER');

  const CategorySource(this.value);

  /// Stored string value.
  final String value;
}

/// One editable line on the review screen.
class ReceiptItemReview {
  const ReceiptItemReview({
    required this.description,
    required this.quantity,
    required this.unit,
    required this.unitPriceCents,
    required this.totalPriceCents,
    required this.categoryId,
    required this.categorySource,
    this.code,
    this.lineNumber,
    this.aiSuggestedCategory,
    this.priceMissing = false,
    this.descriptionMissing = false,
    this.totalSource = TotalSource.read,
    this.printedTotalCents,
  });

  final String? code;

  /// 1-based position of this line in the original ticket; kept so saving can
  /// persist `receipt_item.line_number` (T-25, D-75). Not renumbered when a
  /// line is removed on the review screen.
  final int? lineNumber;
  final String description;
  final double quantity;

  /// UN | KG | L | OTHER.
  final String unit;

  /// Unit price in cents; 0 when not read (see [priceMissing]).
  final int unitPriceCents;

  /// Line total in cents; negative for a discount line; 0 when not read (see
  /// [priceMissing]).
  final int totalPriceCents;

  /// No usable price was read (no-AI OCR, T-24): shown empty, blocks saving.
  final bool priceMissing;

  /// No description was read (no-AI OCR, T-24): asks for the name, blocks save.
  final bool descriptionMissing;

  /// How [totalPriceCents] was obtained (T-24): drives the badges.
  final TotalSource totalSource;

  /// Printed total when it did not match quantity × unit price (T-24).
  final int? printedTotalCents;

  /// This line cannot be saved yet: no price, or no name (T-24).
  bool get incomplete => priceMissing || description.trim().isEmpty;

  /// A non-blocking issue to flag with the "Revisar" badge (T-24).
  bool get needsReview =>
      priceMissing ||
      descriptionMissing ||
      totalSource == TotalSource.mismatch;

  /// Chosen category id. The reserved "Sem categoria" id means uncategorized.
  final String categoryId;

  /// Where [categoryId] came from.
  final CategorySource categorySource;

  /// Category name the AI proposed (pt_BR), or the new-category name suggested
  /// for a "Sem categoria" line; kept in `receipt_item.ai_suggested_category`.
  final String? aiSuggestedCategory;

  /// Whether this line is a weighed product (checked against its line total).
  bool get isWeighed => unit == 'KG' || unit == 'L';

  ReceiptItemReview copyWith({
    String? categoryId,
    CategorySource? categorySource,
    String? description,
    int? unitPriceCents,
    int? totalPriceCents,
    bool? priceMissing,
    bool? descriptionMissing,
    TotalSource? totalSource,
  }) =>
      ReceiptItemReview(
        code: code,
        lineNumber: lineNumber,
        description: description ?? this.description,
        quantity: quantity,
        unit: unit,
        unitPriceCents: unitPriceCents ?? this.unitPriceCents,
        totalPriceCents: totalPriceCents ?? this.totalPriceCents,
        categoryId: categoryId ?? this.categoryId,
        categorySource: categorySource ?? this.categorySource,
        aiSuggestedCategory: aiSuggestedCategory,
        priceMissing: priceMissing ?? this.priceMissing,
        descriptionMissing: descriptionMissing ?? this.descriptionMissing,
        totalSource: totalSource ?? this.totalSource,
        printedTotalCents: printedTotalCents,
      );
}

/// A receipt the user confirmed on the review screen, ready to persist.
class ConfirmedReceipt {
  const ConfirmedReceipt({
    required this.source,
    required this.extractionSource,
    required this.issuedAt,
    required this.totalCents,
    required this.items,
    this.merchant,
    this.cnpj,
    this.accessKey,
    this.paymentMethod,
  });

  /// QR | PHOTO.
  final String source;

  /// SEFAZ | AI.
  final String extractionSource;

  final String? merchant;
  final String? cnpj;

  /// NFC-e access key (digits only); null/empty for a photo without a key.
  final String? accessKey;

  final String issuedAt;
  final String? paymentMethod;
  final int totalCents;
  final List<ReceiptItemReview> items;
}
