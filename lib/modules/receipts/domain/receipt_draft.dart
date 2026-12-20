/// In-memory draft of a receipt read from a QR/SEFAZ page (RF-01). Nothing is
/// persisted here; the user confirms it later on the review screen (RF-02,
/// T-10). Categories are assigned during review/AI, so they are absent here.
class ReceiptDraft {
  const ReceiptDraft({
    required this.items,
    required this.totalCents,
    required this.issuedAt,
    this.merchant,
    this.cnpj,
    this.accessKey,
    this.paymentMethod,
  });

  /// Store name.
  final String? merchant;

  /// Merchant CNPJ, as printed (may be masked on the public page).
  final String? cnpj;

  /// 44-digit NFC-e access key (digits only), when present.
  final String? accessKey;

  /// ISO 8601 emission date-time with offset (SEFAZ-SP is `-03:00`).
  final String issuedAt;

  /// Payment method(s), e.g. "Cartão de Débito".
  final String? paymentMethod;

  /// Amount to pay, in integer cents.
  final int totalCents;

  /// Line items, in the order read.
  final List<ReceiptItemDraft> items;
}

/// A single product line of a [ReceiptDraft].
class ReceiptItemDraft {
  const ReceiptItemDraft({
    required this.description,
    required this.quantity,
    required this.unit,
    required this.unitPriceCents,
    required this.totalPriceCents,
    this.code,
  });

  /// SEFAZ product code, when present.
  final String? code;

  final String description;

  /// Quantity (fractional for weighed products, e.g. 0.724 kg).
  final double quantity;

  /// Normalized unit: one of `UN`, `KG`, `L`, `OTHER`.
  final String unit;

  final int unitPriceCents;

  /// Line total in cents; negative for a discount line.
  final int totalPriceCents;
}
