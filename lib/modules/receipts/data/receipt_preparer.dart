import 'package:monatiza/modules/ai/ai.dart'
    show
        AiCategorizationRequest,
        AiCategorizer,
        AiCategorySuggestion,
        AiException,
        AiProductInput;
import 'package:monatiza/modules/categories/categories.dart'
    show Category, reservedCategoryId;
import 'package:monatiza/modules/receipts/data/category_rule_lookup.dart';
import 'package:monatiza/modules/receipts/data/product_catalog_lookup.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

/// Builds the review rows for a [ReceiptDraft], resolving each line's proposed
/// category.
///
/// With AI (RF-03, decision T-10 #1): (a) `product_catalog` by code+cnpj →
/// (b) the AI suggestion (attached for a photo, or the text categorizer for the
/// QR lines not in (a)) → (c) the reserved "Sem categoria". If the AI fails or
/// has no quota, the affected lines stay uncategorized without blocking.
///
/// In the no-AI mode (RF-05.6, T-11): (a) `product_catalog` → (b)
/// `category_rule` by keyword → (c) "Sem categoria". The AI is never called.
class ReceiptPreparer {
  const ReceiptPreparer({
    required ProductCatalogLookup catalog,
    required CategoryRuleLookup categoryRules,
    required AiCategorizer categorizer,
  })  : _productCatalog = catalog,
        _ruleLookup = categoryRules,
        _aiCategorizer = categorizer;

  final ProductCatalogLookup _productCatalog;
  final CategoryRuleLookup _ruleLookup;
  final AiCategorizer _aiCategorizer;

  Future<List<ReceiptItemReview>> prepare({
    required ReceiptDraft draft,
    required List<Category> leafCategories,
    required bool useAi,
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

    final rows = List<ReceiptItemReview?>.filled(draft.items.length, null);
    final pending = <int>[];

    for (var i = 0; i < draft.items.length; i++) {
      final item = draft.items[i];

      // (a) product_catalog.
      final catalogId = item.code == null ? null : catalogByCode[item.code];
      if (catalogId != null && leafIds.contains(catalogId)) {
        rows[i] = _row(item, catalogId, CategorySource.app, null,
            lineNumber: i + 1);
        continue;
      }

      // (b) AI suggestion already attached (photo path, AI mode).
      final suggestion = suggestionByIndex[i];
      if (useAi && suggestion != null) {
        rows[i] = _fromSuggestion(item, suggestion, nameToId, lineNumber: i + 1);
        continue;
      }

      pending.add(i);
    }

    if (pending.isNotEmpty) {
      if (useAi) {
        await _fillWithAi(draft, pending, leafCategories, nameToId, rows);
      } else {
        await _fillWithRules(draft, pending, leafIds, rows);
      }
    }

    return [for (final row in rows) row!];
  }

  /// (b, AI mode) categorizes the pending QR lines with the text categorizer.
  Future<void> _fillWithAi(
    ReceiptDraft draft,
    List<int> pending,
    List<Category> leafCategories,
    Map<String, String> nameToId,
    List<ReceiptItemReview?> rows,
  ) async {
    final results = await _categorizeQr(
      [for (final i in pending) draft.items[i]],
      pending,
      [for (final c in leafCategories) c.name],
    );
    for (final i in pending) {
      final suggestion = results[i];
      rows[i] = suggestion == null
          ? _row(draft.items[i], reservedCategoryId, CategorySource.ai, null,
              lineNumber: i + 1)
          : _fromSuggestion(draft.items[i], suggestion, nameToId,
              lineNumber: i + 1);
    }
  }

  /// (b, no-AI mode) proposes a category by keyword from `category_rule`.
  Future<void> _fillWithRules(
    ReceiptDraft draft,
    List<int> pending,
    Set<String> leafIds,
    List<ReceiptItemReview?> rows,
  ) async {
    final rules = await _ruleLookup.rules();
    for (final i in pending) {
      final item = draft.items[i];
      final ruleId = CategoryRuleLookup.match(rules, item.description);
      rows[i] = (ruleId != null && leafIds.contains(ruleId))
          ? _row(item, ruleId, CategorySource.app, null, lineNumber: i + 1)
          : _row(item, reservedCategoryId, CategorySource.app, null,
              lineNumber: i + 1);
    }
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
    Map<String, String> nameToId, {
    required int lineNumber,
  }) {
    final leafId = nameToId[suggestion.category];
    if (leafId != null) {
      return _row(item, leafId, CategorySource.ai, suggestion.category,
          lineNumber: lineNumber);
    }
    return _row(
      item,
      reservedCategoryId,
      CategorySource.ai,
      suggestion.suggestedNewCategory,
      lineNumber: lineNumber,
    );
  }

  ReceiptItemReview _row(
    ReceiptItemDraft item,
    String categoryId,
    CategorySource source,
    String? aiSuggestedCategory, {
    required int lineNumber,
  }) =>
      ReceiptItemReview(
        code: item.code,
        lineNumber: lineNumber,
        description: item.description,
        quantity: item.quantity,
        unit: item.unit,
        unitPriceCents: item.unitPriceCents,
        totalPriceCents: item.totalPriceCents,
        categoryId: categoryId,
        categorySource: source,
        aiSuggestedCategory: aiSuggestedCategory,
        priceMissing: item.priceMissing,
        descriptionMissing: item.descriptionMissing,
        totalSource: item.totalSource,
        printedTotalCents: item.printedTotalCents,
      );
}
