import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';

/// Parses the SEFAZ-SP "Consulta Resumida" NFC-e HTML into a [ReceiptDraft].
///
/// The page is built for people, not as an API, so parsing is defensive:
/// missing optional fields are tolerated, but missing items, total or emission
/// date raise a [SefazParseException] (RF-01.4). The "Trib. Aprox"/Lei 12.741
/// line, "Troco", card digits, cashier and authorization number are ignored.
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
      throw const SefazParseException('No line items found.');
    }

    final totalCents = _parseCents(doc.querySelector('.txtMax')?.text);
    if (totalCents == null) {
      throw const SefazParseException('Total amount not found.');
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
      items: items,
    );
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
      if (quantity == null || unitPrice == null || total == null) {
        throw SefazParseException('Could not read line "$description".');
      }
      items.add(
        ReceiptItemDraft(
          code: _digits(row.querySelector('.RCod')?.text),
          description: description,
          quantity: quantity,
          unit: _normalizeUnit(_labelled(row, '.RUN')),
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
    final raw = doc.querySelector('.chave')?.text;
    final digits = _digits(raw);
    return digits;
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
