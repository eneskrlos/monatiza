import 'dart:convert';

import 'package:monatiza/modules/ai/data/ai_prompt.dart' show reservedCategoryLabel;
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart' show AiUsage;
import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';
import 'package:monatiza/modules/ai/domain/ai_receipt_reader.dart';

const Set<String> _allowedUnits = {'UN', 'KG', 'L', 'OTHER'};

/// Brazil offset applied to the emission date when the model omits a timezone
/// (D-32, decision #5 of T-09).
const String _brOffset = '-03:00';

/// Parses and validates the model's JSON into an [AiReceiptExtraction]
/// (RF-04.8). Always validates (JSON shape, categories, units) because some
/// firebase_ai versions do not fully enforce the schema. Monetary amounts come
/// as numbers in reais and are converted to integer cents with `round()`.
AiReceiptExtraction parseReceiptExtraction(
  String? jsonText,
  Set<String> allowed,
  AiUsage usage,
) {
  if (jsonText == null || jsonText.trim().isEmpty) {
    throw const AiInvalidResponseException('Empty response.');
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    throw const AiInvalidResponseException('Response is not valid JSON.');
  }

  if (decoded is! Map || decoded['items'] is! List) {
    throw const AiInvalidResponseException('Response has no "items" list.');
  }

  final total = decoded['total'];
  if (total is! num) {
    throw const AiInvalidResponseException('Missing or invalid "total".');
  }

  final items = <AiReceiptItem>[];
  for (final raw in decoded['items'] as List) {
    if (raw is! Map) {
      throw const AiInvalidResponseException('An item is not an object.');
    }
    final description = raw['description'];
    final quantity = raw['quantity'];
    final unit = raw['unit'];
    final unitPrice = raw['unit_price'];
    final totalPrice = raw['total_price'];
    final category = raw['category'];
    if (description is! String ||
        quantity is! num ||
        unit is! String ||
        unitPrice is! num ||
        totalPrice is! num ||
        category is! String) {
      throw const AiInvalidResponseException('An item has invalid fields.');
    }
    if (!_allowedUnits.contains(unit)) {
      throw AiInvalidResponseException('Unknown unit "$unit".');
    }
    if (!allowed.contains(category)) {
      throw AiInvalidResponseException('Unknown category "$category".');
    }
    final rawSuggestion = raw['suggested_new_category'];
    final suggestion =
        (rawSuggestion is String && rawSuggestion.trim().isNotEmpty)
            ? rawSuggestion.trim()
            : null;
    final rawCode = raw['code'];
    final code =
        (rawCode is String && rawCode.trim().isNotEmpty) ? rawCode.trim() : null;

    items.add(
      AiReceiptItem(
        code: code,
        description: description,
        quantity: quantity.toDouble(),
        unit: unit,
        unitPriceCents: _toCents(unitPrice),
        totalPriceCents: _toCents(totalPrice),
        category: category,
        // A suggestion only makes sense for the reserved category.
        suggestedNewCategory:
            category == reservedCategoryLabel ? suggestion : null,
      ),
    );
  }

  return AiReceiptExtraction(
    merchant: _nullableString(decoded['merchant']),
    cnpj: _nullableString(decoded['cnpj']),
    accessKey: _nullableString(decoded['access_key']),
    issuedAt: _normalizeIssuedAt(decoded['issued_at']),
    currency: _nullableString(decoded['currency']),
    paymentMethod: _nullableString(decoded['payment_method']),
    totalCents: _toCents(total),
    items: items,
    usage: usage,
  );
}

/// Reais (as a JSON number) to integer cents, rounding to the nearest cent
/// (decision #4 of T-09).
int _toCents(num reais) => (reais * 100).round();

String? _nullableString(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}

String _normalizeIssuedAt(Object? value) {
  if (value is! String) return '';
  return normalizeIssuedAt(value);
}

/// Normalizes the model's emission date to a parseable ISO 8601 string with a
/// timezone offset, or returns `''` when it cannot be interpreted (T-22).
///
/// Accepts ISO (`YYYY-MM-DD`, with an optional `T`/space time and an optional
/// zone) and Brazilian `dd/mm/aaaa` (with an optional `hh:mm[:ss]`). An
/// ambiguous numeric date is read as `dd/mm/aaaa`; an impossible date (e.g.
/// 31/02) and anything else yield `''` — the review screen then asks the user
/// for the date, we never invent today's date. A date without a time becomes
/// local midnight `-03:00` (D-32); an existing offset is kept.
String normalizeIssuedAt(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return '';

  final iso = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})'
    r'(?:[T ](\d{1,2}):(\d{2})(?::(\d{2}))?)?'
    r'\s*(Z|[+-]\d{2}:?\d{2})?$',
  ).firstMatch(s);
  if (iso != null) {
    return _buildIssuedAt(
      year: int.parse(iso.group(1)!),
      month: int.parse(iso.group(2)!),
      day: int.parse(iso.group(3)!),
      hour: iso.group(4),
      minute: iso.group(5),
      second: iso.group(6),
      zone: iso.group(7),
    );
  }

  final br = RegExp(
    r'^(\d{1,2})/(\d{1,2})/(\d{4})'
    r'(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?$',
  ).firstMatch(s);
  if (br != null) {
    return _buildIssuedAt(
      year: int.parse(br.group(3)!),
      month: int.parse(br.group(2)!),
      day: int.parse(br.group(1)!),
      hour: br.group(4),
      minute: br.group(5),
      second: br.group(6),
      zone: null,
    );
  }

  return '';
}

String _buildIssuedAt({
  required int year,
  required int month,
  required int day,
  String? hour,
  String? minute,
  String? second,
  String? zone,
}) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return '';
  // DateTime rolls impossible dates over (31/02 -> 03/03); reject those.
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return '';

  final h = hour == null ? 0 : int.parse(hour);
  final mi = minute == null ? 0 : int.parse(minute);
  final se = second == null ? 0 : int.parse(second);
  if (h > 23 || mi > 59 || se > 59) return '';

  final zonePart = zone == null ? _brOffset : _normalizeZone(zone);
  if (zonePart == null) return '';

  String p(int n, [int width = 2]) => n.toString().padLeft(width, '0');
  return '${p(year, 4)}-${p(month)}-${p(day)}'
      'T${p(h)}:${p(mi)}:${p(se)}$zonePart';
}

/// Canonicalizes a timezone token to `Z` or `±HH:MM`; `null` if malformed.
String? _normalizeZone(String zone) {
  if (zone == 'Z') return 'Z';
  final m = RegExp(r'^([+-])(\d{2}):?(\d{2})$').firstMatch(zone);
  if (m == null) return null;
  return '${m.group(1)}${m.group(2)}:${m.group(3)}';
}
