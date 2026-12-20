import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/modules/ai/ai.dart'
    show
        AiCategorizationRequest,
        AiCategorizationResult,
        AiCategorizer,
        AiCategorySuggestion,
        AiUnavailableException,
        AiUsage;
import 'package:monatiza/modules/categories/categories.dart'
    show Category, reservedCategoryId;
import 'package:monatiza/modules/receipts/data/product_catalog_lookup.dart';
import 'package:monatiza/modules/receipts/data/receipt_preparer.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

/// Echoes a fixed category for every product; records the request.
class _FakeCategorizer implements AiCategorizer {
  _FakeCategorizer(this._category);
  final String _category;
  AiCategorizationRequest? lastRequest;

  @override
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request) async {
    lastRequest = request;
    return AiCategorizationResult(
      suggestions: [
        for (final p in request.products)
          AiCategorySuggestion(index: p.index, category: _category),
      ],
      usage: const AiUsage(inputTokens: 1, outputTokens: 1),
    );
  }
}

class _ThrowingCategorizer implements AiCategorizer {
  @override
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request) async =>
      throw const AiUnavailableException();
}

void main() {
  late appdb.AppDatabase db;

  final leaves = [
    const Category(id: 'cat-comida', name: 'Comida', parentId: 'p', active: true),
    const Category(id: 'cat-limpeza', name: 'Limpeza', parentId: 'p', active: true),
  ];

  setUp(() => db = appdb.AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> seedCatalog(String cnpj, String code, String categoryId) =>
      db.into(db.productCatalogs).insert(
            appdb.ProductCatalogsCompanion.insert(
              id: 'pc-$code',
              updatedAt: '1',
              updatedBy: 'dev',
              cnpj: cnpj,
              code: code,
              categoryId: categoryId,
            ),
          );

  ReceiptItemDraft draftItem(String description, {String? code}) =>
      ReceiptItemDraft(
        code: code,
        description: description,
        quantity: 1,
        unit: 'UN',
        unitPriceCents: 100,
        totalPriceCents: 100,
      );

  ReceiptDraft draft(List<ReceiptItemDraft> items, {String? cnpj}) => ReceiptDraft(
        items: items,
        totalCents: 100,
        issuedAt: '2026-12-11T09:17:46-03:00',
        cnpj: cnpj,
      );

  test('(a) uses product_catalog for a known code+cnpj (source APP)', () async {
    await seedCatalog('CNPJ1', '111', 'cat-limpeza');
    final preparer = ReceiptPreparer(
      catalog: ProductCatalogLookup(db),
      categorizer: _FakeCategorizer('Comida'),
    );

    final rows = await preparer.prepare(
      draft: draft([draftItem('OMO', code: '111')], cnpj: 'CNPJ1'),
      leafCategories: leaves,
    );

    expect(rows.single.categoryId, 'cat-limpeza');
    expect(rows.single.categorySource, CategorySource.app);
  });

  test('(b-photo) maps an attached AI suggestion (source AI)', () async {
    final preparer = ReceiptPreparer(
      catalog: ProductCatalogLookup(db),
      categorizer: _FakeCategorizer('Comida'),
    );

    final rows = await preparer.prepare(
      draft: draft([draftItem('Arroz')]),
      leafCategories: leaves,
      aiSuggestions: const [AiCategorySuggestion(index: 0, category: 'Comida')],
    );

    expect(rows.single.categoryId, 'cat-comida');
    expect(rows.single.categorySource, CategorySource.ai);
    expect(rows.single.aiSuggestedCategory, 'Comida');
  });

  test('(b-QR) calls the text categorizer only for lines not in the catalog',
      () async {
    await seedCatalog('CNPJ1', '111', 'cat-limpeza');
    final fake = _FakeCategorizer('Comida');
    final preparer = ReceiptPreparer(
      catalog: ProductCatalogLookup(db),
      categorizer: fake,
    );

    final rows = await preparer.prepare(
      draft: draft(
        [draftItem('OMO', code: '111'), draftItem('Arroz', code: '222')],
        cnpj: 'CNPJ1',
      ),
      leafCategories: leaves,
    );

    // Only the second line (not in catalog) went to the AI.
    expect(fake.lastRequest!.products.length, 1);
    expect(fake.lastRequest!.products.single.index, 1);
    expect(rows[0].categorySource, CategorySource.app);
    expect(rows[0].categoryId, 'cat-limpeza');
    expect(rows[1].categorySource, CategorySource.ai);
    expect(rows[1].categoryId, 'cat-comida');
  });

  test('(c) a Sem categoria suggestion keeps the proposed new-category name',
      () async {
    final preparer = ReceiptPreparer(
      catalog: ProductCatalogLookup(db),
      categorizer: _FakeCategorizer('Comida'),
    );

    final rows = await preparer.prepare(
      draft: draft([draftItem('Ração')]),
      leafCategories: leaves,
      aiSuggestions: const [
        AiCategorySuggestion(
          index: 0,
          category: 'Sem categoria',
          suggestedNewCategory: 'Pet',
        ),
      ],
    );

    expect(rows.single.categoryId, reservedCategoryId);
    expect(rows.single.aiSuggestedCategory, 'Pet');
  });

  test('AI failure leaves QR lines uncategorized without throwing', () async {
    final preparer = ReceiptPreparer(
      catalog: ProductCatalogLookup(db),
      categorizer: _ThrowingCategorizer(),
    );

    final rows = await preparer.prepare(
      draft: draft([draftItem('Arroz', code: '222')], cnpj: 'CNPJ1'),
      leafCategories: leaves,
    );

    expect(rows.single.categoryId, reservedCategoryId);
  });
}
