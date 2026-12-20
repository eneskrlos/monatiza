import 'package:firebase_ai/firebase_ai.dart';

import 'package:monatiza/modules/ai/data/ai_prompt.dart';

/// Builds the structured-output schema (RF-04.5): an object with `items`, each
/// `{ index, category, suggested_new_category }`. The `category` enum is the
/// active leaf categories plus the reserved "Sem categoria".
///
/// Firebase AI Logic treats every property as required unless listed in
/// `optionalProperties`; `suggested_new_category` is optional and nullable.
Schema buildCategorizationSchema(List<String> leafCategories) {
  final allowed = <String>{...leafCategories, reservedCategoryLabel}.toList();
  return Schema.object(
    properties: {
      'items': Schema.array(
        items: Schema.object(
          properties: {
            'index': Schema.integer(),
            'category': Schema.enumString(enumValues: allowed),
            'suggested_new_category': Schema.string(nullable: true),
          },
          optionalProperties: ['suggested_new_category'],
        ),
      ),
    },
  );
}

/// The set of category names accepted in a response for [leafCategories].
Set<String> allowedCategories(List<String> leafCategories) =>
    <String>{...leafCategories, reservedCategoryLabel};
