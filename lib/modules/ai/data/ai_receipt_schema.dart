import 'package:firebase_ai/firebase_ai.dart';

import 'package:monatiza/modules/ai/data/ai_prompt.dart' show reservedCategoryLabel;

/// Builds the structured-output schema for the photo extraction (plan.md §6,
/// RF-04.5): the receipt fields plus an `items` array. Each item's `category`
/// enum is the active leaf categories plus the reserved "Sem categoria".
///
/// Firebase AI Logic treats every property as required unless listed in
/// `optionalProperties`; `code` and `suggested_new_category` are optional and
/// nullable (not every line has a code; a suggestion only exists for the
/// reserved category).
Schema buildReceiptSchema(List<String> leafCategories) {
  final allowed = <String>{...leafCategories, reservedCategoryLabel}.toList();
  return Schema.object(
    properties: {
      'merchant': Schema.string(nullable: true),
      'cnpj': Schema.string(nullable: true),
      'access_key': Schema.string(nullable: true),
      'issued_at': Schema.string(),
      'currency': Schema.string(nullable: true),
      'payment_method': Schema.string(nullable: true),
      'total': Schema.number(),
      'items': Schema.array(
        items: Schema.object(
          properties: {
            'code': Schema.string(nullable: true),
            'description': Schema.string(),
            'quantity': Schema.number(),
            'unit': Schema.enumString(enumValues: const ['UN', 'KG', 'L', 'OTHER']),
            'unit_price': Schema.number(),
            'total_price': Schema.number(),
            'category': Schema.enumString(enumValues: allowed),
            'suggested_new_category': Schema.string(nullable: true),
          },
          optionalProperties: const ['code', 'suggested_new_category'],
        ),
      ),
    },
    optionalProperties: const [
      'merchant',
      'cnpj',
      'access_key',
      'currency',
      'payment_method',
    ],
  );
}

/// The set of category names accepted in a response for [leafCategories].
Set<String> allowedReceiptCategories(List<String> leafCategories) =>
    <String>{...leafCategories, reservedCategoryLabel};
