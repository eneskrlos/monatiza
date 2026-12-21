import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/modules/categories/categories.dart'
    show reservedCategoryId;
import 'package:monatiza/modules/reports/data/reports_repository_drift.dart';
import 'package:monatiza/modules/reports/domain/report_models.dart';

void main() {
  late appdb.AppDatabase db;
  late ReportsRepositoryDrift repo;

  setUp(() {
    db = appdb.AppDatabase(NativeDatabase.memory());
    repo = ReportsRepositoryDrift(db);
  });
  tearDown(() => db.close());

  Future<void> seedCategory(String id, String name) =>
      db.into(db.categories).insert(
            appdb.CategoriesCompanion.insert(
              id: id,
              updatedAt: '1',
              updatedBy: 'dev',
              name: name,
            ),
          );

  // Inserts a receipt with a single item.
  Future<void> seedLine({
    required String receiptId,
    required String issuedAt,
    required String description,
    required int cents,
    String? categoryId,
    bool receiptDeleted = false,
    bool itemDeleted = false,
  }) async {
    await db.into(db.receipts).insert(
          appdb.ReceiptsCompanion.insert(
            id: receiptId,
            updatedAt: '1',
            updatedBy: 'dev',
            userId: 'u1',
            source: 'MANUAL',
            extractionSource: 'MANUAL',
            issuedAt: issuedAt,
            totalCents: cents,
            deleted: Value(receiptDeleted),
          ),
        );
    await db.into(db.receiptItems).insert(
          appdb.ReceiptItemsCompanion.insert(
            id: '$receiptId-item',
            updatedAt: '1',
            updatedBy: 'dev',
            receiptId: receiptId,
            description: description,
            quantity: 1,
            unit: 'UN',
            unitPriceCents: cents,
            totalPriceCents: cents,
            categorySource: 'USER',
            categoryId: Value(categoryId),
            deleted: Value(itemDeleted),
          ),
        );
  }

  final dec = DateRange(start: DateTime(2026, 12), end: DateTime(2026, 12, 31));

  group('categoryTotals', () {
    test('sums by category, highest first, within the range', () async {
      await seedCategory('cat-comida', 'Comida');
      await seedCategory('cat-limpeza', 'Limpeza');
      await seedLine(
          receiptId: 'a',
          issuedAt: '2026-12-05T10:00:00-03:00',
          description: 'Arroz',
          cents: 1000,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'b',
          issuedAt: '2026-12-10T10:00:00-03:00',
          description: 'Feijão',
          cents: 500,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'c',
          issuedAt: '2026-12-11T10:00:00-03:00',
          description: 'Sabão',
          cents: 2000,
          categoryId: 'cat-limpeza');

      final totals = await repo.categoryTotals(dec).first;

      expect(totals.map((t) => t.categoryName), ['Limpeza', 'Comida']);
      expect(totals.map((t) => t.totalCents), [2000, 1500]);
      // Total matches the base.
      final sum = totals.fold<int>(0, (s, t) => s + t.totalCents);
      expect(sum, 3500);
    });

    test('excludes deleted receipts and deleted items', () async {
      await seedCategory('cat-comida', 'Comida');
      await seedLine(
          receiptId: 'ok',
          issuedAt: '2026-12-05T10:00:00-03:00',
          description: 'Arroz',
          cents: 1000,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'delR',
          issuedAt: '2026-12-06T10:00:00-03:00',
          description: 'Arroz',
          cents: 9999,
          categoryId: 'cat-comida',
          receiptDeleted: true);
      await seedLine(
          receiptId: 'delI',
          issuedAt: '2026-12-07T10:00:00-03:00',
          description: 'Arroz',
          cents: 8888,
          categoryId: 'cat-comida',
          itemDeleted: true);

      final totals = await repo.categoryTotals(dec).first;
      expect(totals.single.totalCents, 1000);
    });

    test('excludes receipts outside the range', () async {
      await seedCategory('cat-comida', 'Comida');
      await seedLine(
          receiptId: 'in',
          issuedAt: '2026-12-31T23:00:00-03:00',
          description: 'Arroz',
          cents: 100,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'before',
          issuedAt: '2026-11-30T10:00:00-03:00',
          description: 'Arroz',
          cents: 200,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'after',
          issuedAt: '2027-01-01T10:00:00-03:00',
          description: 'Arroz',
          cents: 400,
          categoryId: 'cat-comida');

      final totals = await repo.categoryTotals(dec).first;
      expect(totals.single.totalCents, 100);
    });

    test('null category_id is counted as the reserved category', () async {
      await seedCategory(reservedCategoryId, 'Sem categoria');
      await seedLine(
          receiptId: 'x',
          issuedAt: '2026-12-05T10:00:00-03:00',
          description: 'Misterio',
          cents: 700,
          categoryId: null);

      final totals = await repo.categoryTotals(dec).first;
      expect(totals.single.categoryId, reservedCategoryId);
      expect(totals.single.categoryName, 'Sem categoria');
      expect(totals.single.totalCents, 700);
    });
  });

  group('monthlyTotals', () {
    test('groups by month and category across the month range', () async {
      await seedCategory('cat-comida', 'Comida');
      await seedLine(
          receiptId: 'oct',
          issuedAt: '2026-10-15T10:00:00-03:00',
          description: 'Arroz',
          cents: 300,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'dec1',
          issuedAt: '2026-12-05T10:00:00-03:00',
          description: 'Arroz',
          cents: 1000,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'dec2',
          issuedAt: '2026-12-20T10:00:00-03:00',
          description: 'Feijão',
          cents: 500,
          categoryId: 'cat-comida');

      final rows = await repo
          .monthlyTotals(startMonth: '2026-10', endMonth: '2026-12')
          .first;

      expect(rows.length, 2);
      expect(rows.first.month, '2026-10');
      expect(rows.first.totalCents, 300);
      expect(rows.last.month, '2026-12');
      expect(rows.last.totalCents, 1500);
    });
  });

  group('productTotals', () {
    test('sums by description within a category and counts lines', () async {
      await seedCategory('cat-comida', 'Comida');
      await seedLine(
          receiptId: 'a',
          issuedAt: '2026-12-05T10:00:00-03:00',
          description: 'Arroz',
          cents: 1000,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'b',
          issuedAt: '2026-12-10T10:00:00-03:00',
          description: 'Arroz',
          cents: 500,
          categoryId: 'cat-comida');
      await seedLine(
          receiptId: 'c',
          issuedAt: '2026-12-11T10:00:00-03:00',
          description: 'Feijão',
          cents: 200,
          categoryId: 'cat-comida');

      final products = await repo
          .productTotals(categoryId: 'cat-comida', range: dec)
          .first;

      expect(products.first.description, 'Arroz');
      expect(products.first.totalCents, 1500);
      expect(products.first.lineCount, 2);
      expect(products.last.description, 'Feijão');
      expect(products.last.totalCents, 200);
    });
  });
}
