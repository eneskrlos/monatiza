import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/categories/categories.dart' show reservedCategoryId;
import 'package:monatiza/modules/receipts/data/receipt_repository_drift.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

void main() {
  late appdb.AppDatabase db;
  late ReceiptRepositoryDrift repo;

  setUp(() {
    db = appdb.AppDatabase(NativeDatabase.memory());
    final clock = HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 20)));
    repo = ReceiptRepositoryDrift(
      database: db,
      clock: clock,
      deviceId: 'dev',
      userId: 'user-1',
    );
  });
  tearDown(() => db.close());

  ReceiptItemReview item({
    String? code,
    String categoryId = 'cat-comida',
    CategorySource source = CategorySource.user,
    String? aiSuggested,
    int total = 100,
    int? lineNumber,
  }) =>
      ReceiptItemReview(
        code: code,
        lineNumber: lineNumber,
        description: 'Produto',
        quantity: 1,
        unit: 'UN',
        unitPriceCents: total,
        totalPriceCents: total,
        categoryId: categoryId,
        categorySource: source,
        aiSuggestedCategory: aiSuggested,
      );

  ConfirmedReceipt receipt({
    String? accessKey,
    String cnpj = '50.472.851/0001-05',
    required List<ReceiptItemReview> items,
  }) =>
      ConfirmedReceipt(
        source: 'QR',
        extractionSource: 'SEFAZ',
        merchant: 'Shibata',
        cnpj: cnpj,
        accessKey: accessKey,
        issuedAt: '2026-12-11T09:17:46-03:00',
        paymentMethod: 'Cartão de Débito',
        totalCents: 100,
        items: items,
      );

  test('saves the receipt and its items', () async {
    final id = await repo.save(receipt(
      accessKey: 'KEY1',
      items: [item(code: '123')],
    ));

    final receipts = await db.select(db.receipts).get();
    expect(receipts.length, 1);
    expect(receipts.single.id, id);
    expect(receipts.single.userId, 'user-1');
    expect(receipts.single.source, 'QR');
    expect(receipts.single.accessKey, 'KEY1');

    final items = await db.select(db.receiptItems).get();
    expect(items.length, 1);
    expect(items.single.receiptId, id);
    expect(items.single.categoryId, 'cat-comida');
    expect(items.single.categorySource, 'USER');
  });

  test('persists each line_number as given (T-25)', () async {
    final id = await repo.save(receipt(
      accessKey: 'KEYLN',
      items: [
        item(code: '1', lineNumber: 1),
        item(code: '2', lineNumber: 2),
      ],
    ));

    final items = await (db.select(db.receiptItems)
          ..where((t) => t.receiptId.equals(id)))
        .get();
    final byCode = {for (final it in items) it.code: it.lineNumber};
    expect(byCode['1'], 1);
    expect(byCode['2'], 2);
  });

  test('refuses a duplicate non-empty access key', () async {
    await repo.save(receipt(accessKey: 'DUP', items: [item(code: '1')]));
    expect(
      () => repo.save(receipt(accessKey: 'DUP', items: [item(code: '2')])),
      throwsA(isA<DuplicateReceiptException>()),
    );
  });

  test('allows several receipts without an access key (photo)', () async {
    await repo.save(receipt(accessKey: null, items: [item(code: '1')]));
    await repo.save(receipt(accessKey: '', items: [item(code: '2')]));
    final receipts = await db.select(db.receipts).get();
    expect(receipts.length, 2);
  });

  test('normalizes the access key on save (T-28)', () async {
    await repo.save(receipt(
      accessKey: '3526 1212 abc3 4501 de35 6500 1000 0000 0111 2345 6781',
      items: [item(code: '1')],
    ));
    final receipts = await db.select(db.receipts).get();
    expect(receipts.single.accessKey,
        '35261212ABC34501DE35650010000000011123456781');
  });

  test('detects a duplicate regardless of case and separators (T-28)', () async {
    await repo.save(receipt(accessKey: 'ab-cd', items: [item(code: '1')]));
    expect(
      () => repo.save(receipt(accessKey: 'AB CD', items: [item(code: '2')])),
      throwsA(isA<DuplicateReceiptException>()),
    );
  });

  test('accessKeyExists reflects a stored (normalized) key (T-28)', () async {
    await repo.save(receipt(accessKey: 'ab cd', items: [item(code: '1')]));
    expect(await repo.accessKeyExists('AB-CD'), isTrue);
    expect(await repo.accessKeyExists('other'), isFalse);
    expect(await repo.accessKeyExists('  '), isFalse);
  });

  test('writes product_catalog for coded, categorized lines', () async {
    await repo.save(receipt(
      accessKey: 'K',
      items: [item(code: '7891150020689', categoryId: 'cat-limpeza')],
    ));
    final catalog = await db.select(db.productCatalogs).get();
    expect(catalog.length, 1);
    expect(catalog.single.cnpj, '50.472.851/0001-05');
    expect(catalog.single.code, '7891150020689');
    expect(catalog.single.categoryId, 'cat-limpeza');
  });

  test('does not write product_catalog for uncategorized lines', () async {
    await repo.save(receipt(
      accessKey: 'K2',
      items: [item(code: '999', categoryId: reservedCategoryId)],
    ));
    final catalog = await db.select(db.productCatalogs).get();
    expect(catalog, isEmpty);
  });

  test('does not write product_catalog for lines without a code', () async {
    await repo.save(receipt(accessKey: 'K3', items: [item(code: null)]));
    final catalog = await db.select(db.productCatalogs).get();
    expect(catalog, isEmpty);
  });

  test('updates an existing product_catalog entry (latest wins)', () async {
    await repo.save(receipt(
      accessKey: 'A',
      items: [item(code: '55', categoryId: 'cat-a')],
    ));
    await repo.save(receipt(
      accessKey: 'B',
      items: [item(code: '55', categoryId: 'cat-b')],
    ));
    final catalog = await db.select(db.productCatalogs).get();
    expect(catalog.length, 1);
    expect(catalog.single.categoryId, 'cat-b');
  });
}
