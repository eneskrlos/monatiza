import 'dart:convert';

import 'package:monatiza/modules/ai/data/ai_prompt.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';
import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';

/// Parses and validates the model's JSON into suggestions (RF-04.8). Always
/// validates against [allowed], because some firebase_ai versions do not fully
/// enforce the enum in the schema.
List<AiCategorySuggestion> parseCategorization(
  String? jsonText,
  Set<String> allowed,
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

  final suggestions = <AiCategorySuggestion>[];
  for (final raw in decoded['items'] as List) {
    if (raw is! Map) {
      throw const AiInvalidResponseException('An item is not an object.');
    }
    final index = raw['index'];
    final category = raw['category'];
    if (index is! num || category is! String) {
      throw const AiInvalidResponseException('An item has invalid fields.');
    }
    if (!allowed.contains(category)) {
      throw AiInvalidResponseException('Unknown category "$category".');
    }
    final rawSuggestion = raw['suggested_new_category'];
    final suggestion = (rawSuggestion is String && rawSuggestion.trim().isNotEmpty)
        ? rawSuggestion.trim()
        : null;
    suggestions.add(
      AiCategorySuggestion(
        index: index.toInt(),
        category: category,
        // A suggestion only makes sense for the reserved category.
        suggestedNewCategory:
            category == reservedCategoryLabel ? suggestion : null,
      ),
    );
  }
  return suggestions;
}
