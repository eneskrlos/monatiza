import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/modules/receipts/domain/access_key.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart'
    show TotalSource;

/// Parses the SEFAZ-SP "Consulta Resumida" NFC-e HTML into a [ReceiptDraft].
///
/// The page is built for people, not as an API, so parsing is defensive:
/// optional fields are tolerated; a line that cannot be fully read is kept and
/// flagged for review instead of aborting the whole ticket (T-27); a total that
/// cannot be read falls back to the sum of the lines (flagged). Only a page with
/// no readable items raises an error — [ReceiptUnavailableException] when it
/// looks like a "note not available" page, otherwise [SefazParseException]
/// (RF-01.4). The "Trib. Aprox"/Lei 12.741 line, "Troco", card digits, cashier
/// and authorization number are ignored.
class SefazHtmlParser {
  const SefazHtmlParser();

  ReceiptDraft parse(String rawHtml) {
    final Document doc;
    try {
      doc = html_parser.parse(rawHtml);
    } on Exception {
      throw const SefazParseException('Invalid HTML.');
    }

    final items = _parseItems(doc);
    if (items.isEmpty) {
      // No product lines: the page is not a receipt we can read. Tell apart a
      // "note not available" page from an unrecognized one (T-27).
      if (_looksUnavailable(doc)) {
        throw const ReceiptUnavailableException('Receipt not available.');
      }
      throw const SefazParseException('No line items found.');
    }

    // Total: if it cannot be read, fall back to the sum of the (readable) line
    // totals and flag it so the review screen asks the user to confirm it
    // (totalRead = false, reusing the T-24 behavior) instead of aborting.
    var totalRead = true;
    var totalCents = _parseCents(doc.querySelector('.txtMax')?.text);
    if (totalCents == null) {
      totalRead = false;
      totalCents = items.fold<int>(0, (sum, it) => sum + it.totalPriceCents);
    }

    final issuedAt = _parseIssuedAt(doc);
    if (issuedAt == null) {
      throw const SefazParseException('Emission date not found.');
    }

    return ReceiptDraft(
      merchant: _clean(doc.querySelector('#u20')?.text),
      cnpj: _parseCnpj(doc),
      accessKey: _parseAccessKey(doc),
      issuedAt: issuedAt,
      paymentMethod: _parsePaymentMethod(doc),
      totalCents: totalCents,
      totalRead: totalRead,
      items: items,
    );
  }

  /// True when the page text signals the note could not be found / is not
  /// available, rather than an unexpected layout (T-27).
  bool _looksUnavailable(Document doc) {
    final text = (doc.body?.text ?? '').toLowerCase();
    const needles = <String>[
      'não localizada',
      'nao localizada',
      'não encontrada',
      'nao encontrada',
      'indispon', // indisponível
      'inexistente',
      'não autorizada',
      'nao autorizada',
    ];
    return needles.any(text.contains);
  }

  List<ReceiptItemDraft> _parseItems(Document doc) {
    final rows = doc.querySelectorAll('#tabResult tr');
    final items = <ReceiptItemDraft>[];
    for (final row in rows) {
      final description = _clean(row.querySelector('span.txtTit')?.text);
      if (description == null || description.isEmpty) {
        continue; // not a product row
      }
      final quantity = _parseDouble(_labelled(row, '.Rqtd'));
      final unitPrice = _parseCents(_labelled(row, '.RvlUnit'));
      final total = _parseCents(row.querySelector('.valor')?.text);
      final code = _digits(row.querySelector('.RCod')?.text);
      final unit = _normalizeUnit(_labelled(row, '.RUN'));
      if (quantity == null || unitPrice == null || total == null) {
        // A line we could not fully read is NOT dropped and NOT invented: it
        // goes to the review screen flagged (priceMissing → "Sem preço",
        // blocks saving until the user fills it). The partial sum vs. total is
        // then compared there (RF-01.4, RF-02.4, T-27). Quantity falls back to
        // 1 only as a placeholder for an otherwise-flagged line.
        items.add(
          ReceiptItemDraft(
            code: code,
            description: description,
            quantity: quantity ?? 1,
            unit: unit,
            unitPriceCents: unitPrice ?? 0,
            totalPriceCents: total ?? 0,
            priceMissing: true,
            totalSource: TotalSource.missing,
          ),
        );
        continue;
      }
      items.add(
        ReceiptItemDraft(
          code: code,
          description: description,
          quantity: quantity,
          unit: unit,
          unitPriceCents: unitPrice,
          totalPriceCents: total,
        ),
      );
    }
    return items;
  }

  String? _parseCnpj(Document doc) {
    for (final el in doc.querySelectorAll('.text')) {
      final text = el.text;
      if (text.contains('CNPJ')) {
        final value = _clean(text.replaceFirst(RegExp(r'.*CNPJ:'), ''));
        return (value == null || value.isEmpty) ? null : value;
      }
    }
    return null;
  }

  String? _parseAccessKey(Document doc) {
    // Keep letters: since NT 2025.001 the key may be alphanumeric. Normalizing
    // (strip separators, upper-case) — not `_digits` — so a lettered key is not
    // mutilated (T-28). The check digit is validated later, on the review
    // screen, so an unreadable key is not silently dropped here.
    final raw = doc.querySelector('.chave')?.text;
    return AccessKey.normalize(raw);
  }

  /// Reads "Emissão: dd/mm/aaaa HH:MM:SS" and returns ISO 8601 with the
  /// SEFAZ-SP offset (`-03:00`).
  String? _parseIssuedAt(Document doc) {
    final text = doc.body?.text ?? '';
    final match = RegExp(
      r'Emiss[\u00E3a]o:\s*(\d{2})/(\d{2})/(\d{4})\s+(\d{2}:\d{2}:\d{2})',
    ).firstMatch(text);
    if (match == null) return null;
    final day = match.group(1)!;
    final month = match.group(2)!;
    final year = match.group(3)!;
    final time = match.group(4)!;
    return '$year-$month-${day}T$time-03:00';
  }

  String? _parsePaymentMethod(Document doc) {
    final divs = doc.querySelectorAll('#totalNota > div');
    final methods = <String>[];
    var afterForma = false;
    for (final div in divs) {
      final label = div.querySelector('label');
      if (!afterForma) {
        if (label != null && label.text.contains('Forma de pagamento')) {
          afterForma = true;
        }
        continue;
      }
      final tx = div.querySelector('label.tx');
      if (tx == null) continue;
      final value = _clean(tx.text);
      if (value == null) continue;
      if (value.toLowerCase().startsWith('troco')) break;
      methods.add(value);
    }
    return methods.isEmpty ? null : methods.join(', ');
  }

  /// Returns the text of [selector] inside [scope] with its `<strong>` label and
  /// non-breaking spaces stripped (e.g. "Qtde.:0,724" -> "0,724").
  String? _labelled(Element scope, String selector) {
    final el = scope.querySelector(selector);
    if (el == null) return null;
    final label = el.querySelector('strong')?.text ?? '';
    var value = el.text;
    if (label.isNotEmpty) {
      value = value.replaceFirst(label, '');
    }
    return _clean(value);
  }

  String? _clean(String? value) {
    if (value == null) return null;
    final cleaned =
        value.replaceAll('\u00A0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  String? _digits(String? value) {
    if (value == null) return null;
    final digits = value.replaceAll(RegExp(r'\D'), '');
    return digits.isEmpty ? null : digits;
  }

  double? _parseDouble(String? value) {
    if (value == null) return null;
    final normalized = value.replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  int? _parseCents(String? value) {
    final cleaned = _clean(value);
    if (cleaned == null) return null;
    try {
      return Money.parseToCents(cleaned);
    } on FormatException {
      return null;
    }
  }

  String _normalizeUnit(String? raw) {
    final unit = raw?.toUpperCase().trim();
    switch (unit) {
      case 'UN':
      case 'KG':
      case 'L':
        return unit!;
      default:
        return 'OTHER';
    }
  }
}
