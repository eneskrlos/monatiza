import 'package:monatiza/modules/ai/ai.dart'
    show
        AiCategorizationRequest,
        AiCategorizer,
        AiCategorySuggestion,
        AiException,
        AiProductInput;
import 'package:monatiza/modules/categories/categories.dart'
    show Category, reservedCategoryId;
import 'package:monatiza/modules/receipts/data/product_catalog_lookup.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

/// Builds the review rows for a [ReceiptDraft], resolving each line's proposed
/// category in this order (decision T-10 #1):
///   (a) `product_catalog` by code + cnpj (source APP);
///   (b) the AI suggestion — already attached for a photo, or obtained by
///       calling the text categorizer for the QR lines not found in (a);
///   (c) the reserved "Sem categoria".
/// If the AI fails or has no quota, the affected lines stay uncategorized
/// without blocking (decision T-10 #1).
class ReceiptPreparer {
  const ReceiptPreparer({
    required ProductCatalogLookup catalog,
    required AiCategorizer categorizer,
  })  : _productCatalog = catalog,
        _aiCategorizer = categorizer;

  final ProductCatalogLookup _productCatalog;
  final AiCategorizer _aiCategorizer;

  Future<List<ReceiptItemReview>> prepare({
    required ReceiptDraft draft,
    required List<Category> leafCategories,
    List<AiCategorySuggestion>? aiSuggestions,
  }) async {
    final leafIds = {for (final c in leafCategories) c.id};
    final nameToId = {for (final c in leafCategories) c.name: c.id};

    final catalogByCode = await _productCatalog.categoriesFor(
      draft.cnpj,
      [for (final item in draft.items) item.code ?? ''],
    );

    final suggestionByIndex = <int, AiCategorySuggestion>{
      if (aiSuggestions != null)
        for (final s in aiSuggestions) s.index: s,
    };

    // Lines still uncategorized after (a)+(b-photo): candidates for the QR AI
    // call, kept with their original index.
    final rows = List<ReceiptItemReview?>.filled(draft.items.length, null);
    final pending = <int>[];

    for (var i = 0; i < draft.items.length; i++) {
      final item = draft.items[i];

      // (a) product_catalog.
      final catalogId = item.code == null ? null : catalogByCode[item.code];
      if (catalogId != null && leafIds.contains(catalogId)) {
        rows[i] = _row(item, catalogId, CategorySource.app, null);
        continue;
      }

      // (b) AI suggestion already attached (photo path).
      final suggestion = suggestionByIndex[i];
      if (suggestion != null) {
        rows[i] = _fromSuggestion(item, suggestion, nameToId);
        continue;
      }

      // Otherwise this QR line needs the text categorizer, or stays reserved.
      pending.add(i);
    }

    if (pending.isNotEmpty) {
      final results = await _categorizeQr(
        [for (final i in pending) draft.items[i]],
        pending,
        [for (final c in leafCategories) c.name],
      );
      for (final i in pending) {
        final suggestion = results[i];
        rows[i] = suggestion == null
            ? _row(draft.items[i], reservedCategoryId, CategorySource.ai, null)
            : _fromSuggestion(draft.items[i], suggestion, nameToId);
      }
    }

    return [for (final row in rows) row!];
  }

  /// Calls the text categorizer for the pending QR lines. Returns a map
  /// index -> suggestion; empty if the AI fails or has no quota (lines then
  /// stay uncategorized, no blocking).
  Future<Map<int, AiCategorySuggestion>> _categorizeQr(
    List<ReceiptItemDraft> items,
    List<int> indexes,
    List<String> leafNames,
  ) async {
    try {
      final result = await _aiCategorizer.categorize(
        AiCategorizationRequest(
          products: [
            for (var k = 0; k < items.length; k++)
              AiProductInput(
                index: indexes[k],
                description: items[k].description,
                code: items[k].code,
              ),
          ],
          leafCategories: leafNames,
        ),
      );
      return {for (final s in result.suggestions) s.index: s};
    } on AiException {
      return const {};
    }
  }

  ReceiptItemReview _fromSuggestion(
    ReceiptItemDraft item,
    AiCategorySuggestion suggestion,
    Map<String, String> nameToId,
  ) {
    final leafId = nameToId[suggestion.category];
    if (leafId != null) {
      // A valid leaf category; keep the name in ai_suggested_category.
      return _row(item, leafId, CategorySource.ai, suggestion.category);
    }
    // "Sem categoria": keep the proposed new-category name (if any).
    return _row(
      item,
      reservedCategoryId,
      CategorySource.ai,
      suggestion.suggestedNewCategory,
    );
  }

  ReceiptItemReview _row(
    ReceiptItemDraft item,
    String categoryId,
    CategorySource source,
    String? aiSuggestedCategory,
  ) =>
      ReceiptItemReview(
        code: item.code,
        description: item.description,
        quantity: item.quantity,
        unit: item.unit,
        unitPriceCents: item.unitPriceCents,
        totalPriceCents: item.totalPriceCents,
        categoryId: categoryId,
        categorySource: source,
        aiSuggestedCategory: aiSuggestedCategory,
      );
}
