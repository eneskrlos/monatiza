import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';

/// Best-effort parsing of the raw OCR text of a receipt into draft line items
/// (no-AI photo path, RF-05.6, option (b) of decision T-11 #1). This is
/// intentionally simple: each text line that ends with a Brazilian money token
/// (`12,34` or `1.234,56`) becomes an item (description + price, quantity 1,
/// unit UN). Noise lines (totals, change, taxes, CNPJ/CPF) are skipped. The
/// user fixes everything on the review screen; nothing here needs to be exact.
class MlKitReceiptTextParser {
  const MlKitReceiptTextParser();

  static final RegExp _trailingMoney =
      RegExp(r'(\d{1,3}(?:\.\d{3})*,\d{2})\s*$');

  static const List<String> _noise = [
    'total',
    'troco',
    'valor a pagar',
    'valor pago',
    'trib',
    'cnpj',
    'cpf',
    'subtotal',
    'forma de pagamento',
    'cartão',
    'cartao',
    'dinheiro',
  ];

  /// Parses [fullText] (newline-separated OCR text) into line items.
  List<ReceiptItemDraft> parse(String fullText) {
    final items = <ReceiptItemDraft>[];
    for (final rawLine in fullText.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final match = _trailingMoney.firstMatch(line);
      if (match == null) continue;

      final description = line.substring(0, match.start).trim();
      if (description.isEmpty) continue;

      final lower = description.toLowerCase();
      if (_noise.any(lower.contains)) continue;

      final int cents;
      try {
        cents = Money.parseToCents(match.group(1)!);
      } on FormatException {
        continue;
      }
      if (cents <= 0) continue;

      items.add(
        ReceiptItemDraft(
          description: description,
          quantity: 1,
          unit: 'UN',
          unitPriceCents: cents,
          totalPriceCents: cents,
        ),
      );
    }
    return items;
  }
}
