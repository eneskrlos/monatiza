import 'dart:convert';

import 'package:monatiza/core/time/br_date.dart';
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

/// Ensures the emission date carries a timezone offset. The model returns
/// `YYYY-MM-DDTHH:MM:SS` without one; we apply `-03:00` (D-32, decision #5).
String _normalizeIssuedAt(Object? value) {
  if (value is! String || value.trim().isEmpty) return '';
  final iso = value.trim();
  return BrDate.hasTimeZone(iso) ? iso : '$iso$_brOffset';
}
