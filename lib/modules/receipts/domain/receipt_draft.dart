import 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart'
    show TotalSource;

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
    this.declaredItemCount,
    this.totalRead = true,
  });

  /// Item count printed on the ticket ("QTD. TOTAL DE ITENS"), when read; null
  /// when it could not be read (no-AI OCR, T-24). Used only to warn, never to
  /// block, and never shown as a false warning when null.
  final int? declaredItemCount;

  /// Whether [totalCents] is a value actually read from the ticket. False in
  /// no-AI OCR when the total could not be read (then [totalCents] is the sum
  /// of the line totals as a fallback and the screen asks the user to check it,
  /// T-24).
  final bool totalRead;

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
    this.priceMissing = false,
    this.descriptionMissing = false,
    this.totalSource = TotalSource.read,
    this.printedTotalCents,
  });

  /// SEFAZ product code, when present.
  final String? code;

  final String description;

  /// Quantity (fractional for weighed products, e.g. 0.724 kg).
  final double quantity;

  /// Normalized unit: one of `UN`, `KG`, `L`, `OTHER`.
  final String unit;

  /// Unit price in cents; 0 when it could not be read (see [priceMissing]).
  final int unitPriceCents;

  /// Line total in cents; negative for a discount line; 0 when no price could
  /// be read (see [priceMissing]).
  final int totalPriceCents;

  /// The OCR could not read a usable price for this line (no-AI mode, T-24):
  /// the screen shows it empty ("Sem preço") and blocks saving until filled.
  final bool priceMissing;

  /// The OCR read no description for this line (no-AI mode, T-24): the screen
  /// asks the user to complete the name and blocks saving until filled.
  final bool descriptionMissing;

  /// How [totalPriceCents] was obtained (T-24): read, calculated, mismatch or
  /// missing. Drives the "Calculado"/"Revisar" badges.
  final TotalSource totalSource;

  /// The total as printed, when it was present but did not match
  /// quantity × unit price ([TotalSource.mismatch]); null otherwise (T-24).
  final int? printedTotalCents;
}
