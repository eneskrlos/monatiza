/// AI categorization of a product list (RF-04, text-only path used after QR).
///
/// The interface lives in `domain/` so the provider (today Gemini via Firebase
/// AI Logic) can be swapped later without touching callers (RF-04.11, D-25).
abstract interface class AiCategorizer {
  /// Categorizes [request]'s products. Throws an [AiException] subclass on
  /// failure (quota, unavailable, invalid response, not configured).
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request);
}

/// One product sent for categorization. [index] identifies the product; the
/// response echoes it so results are matched by index, not by description.
class AiProductInput {
  const AiProductInput({
    required this.index,
    required this.description,
    this.code,
  });

  final int index;
  final String description;
  final String? code;
}

/// A categorization request: the products plus the active leaf category names
/// (pt_BR) the model may choose from (RF-03.4/RF-04.4).
class AiCategorizationRequest {
  const AiCategorizationRequest({
    required this.products,
    required this.leafCategories,
  });

  final List<AiProductInput> products;
  final List<String> leafCategories;
}

/// The category chosen for one product (matched by [index]).
class AiCategorySuggestion {
  const AiCategorySuggestion({
    required this.index,
    required this.category,
    this.suggestedNewCategory,
  });

  final int index;

  /// A leaf category name, or the reserved "Sem categoria".
  final String category;

  /// Proposed new category name when [category] is "Sem categoria"; null
  /// otherwise.
  final String? suggestedNewCategory;
}

/// Token usage reported by the model, recorded in `ai_usage` (RF-05.2, D-26).
class AiUsage {
  const AiUsage({required this.inputTokens, required this.outputTokens});

  final int inputTokens;
  final int outputTokens;
}

/// Result of a categorization call: the suggestions and the token usage.
class AiCategorizationResult {
  const AiCategorizationResult({
    required this.suggestions,
    required this.usage,
  });

  final List<AiCategorySuggestion> suggestions;
  final AiUsage usage;
}
