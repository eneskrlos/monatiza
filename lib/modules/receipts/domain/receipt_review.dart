/// Review models for a receipt before it is saved (RF-02, T-10).
///
/// A [ReceiptItemReview] is one editable line on the review screen: the data
/// read from the ticket plus the proposed category and where that proposal came
/// from. [ConfirmedReceipt] is what the repository persists once the user
/// confirms.
library;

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
    this.aiSuggestedCategory,
  });

  final String? code;
  final String description;
  final double quantity;

  /// UN | KG | L | OTHER.
  final String unit;

  final int unitPriceCents;

  /// Line total in cents; negative for a discount line.
  final int totalPriceCents;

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
  }) =>
      ReceiptItemReview(
        code: code,
        description: description,
        quantity: quantity,
        unit: unit,
        unitPriceCents: unitPriceCents,
        totalPriceCents: totalPriceCents,
        categoryId: categoryId ?? this.categoryId,
        categorySource: categorySource ?? this.categorySource,
        aiSuggestedCategory: aiSuggestedCategory,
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
