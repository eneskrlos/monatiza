import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/sync/data/sync_merge.dart';
import 'package:monatiza/modules/sync/data/sync_payload.dart';

/// Tests for every merge rule of RF-10.5, plus the all-or-nothing transaction
/// (the T-15 acceptance criterion).

SyncPayload _payload(Map<String, List<Map<String, Object?>>> tables) {
  final rows = {
    for (final t in kSyncedTables) t: <Map<String, Object?>>[],
  };
  tables.forEach((table, list) => rows[table] = list);
  return SyncPayload(rows);
}

Map<String, Object?> _category({
  required String id,
  required String name,
  required String updatedAt,
  String updatedBy = 'peer',
  int deleted = 0,
}) =>
    {
      'id': id,
      'name': name,
      'parent_id': null,
      'active': 1,
      'updated_at': updatedAt,
      'updated_by': updatedBy,
      'deleted': deleted,
    };

Map<String, Object?> _receipt({
  required String id,
  required String updatedAt,
  String? accessKey,
  String extractionSource = 'AI',
  String updatedBy = 'peer',
  int totalCents = 1000,
  int deleted = 0,
}) =>
    {
      'id': id,
      'user_id': 'u1',
      'source': 'PHOTO',
      'extraction_source': extractionSource,
      'merchant': null,
      'cnpj': null,
      'access_key': accessKey,
      'issued_at': '2026-12-20T10:00:00-03:00',
      'payment_method': null,
      'total_cents': totalCents,
      'note': null,
      'updated_at': updatedAt,
      'updated_by': updatedBy,
      'deleted': deleted,
    };

Map<String, Object?> _item({
  required String id,
  required String receiptId,
  required String updatedAt,
  int? lineNumber,
  String? code,
  double quantity = 1,
  int totalPriceCents = 1000,
  String? categoryId,
  String categorySource = 'USER',
  String updatedBy = 'peer',
  int deleted = 0,
}) =>
    {
      'id': id,
      'receipt_id': receiptId,
      'code': code,
      'line_number': lineNumber,
      'description': 'item $id',
      'quantity': quantity,
      'unit': 'UN',
      'unit_price_cents': totalPriceCents,
      'total_price_cents': totalPriceCents,
      'category_id': categoryId,
      'ai_suggested_category': null,
      'category_source': categorySource,
      'updated_at': updatedAt,
      'updated_by': updatedBy,
      'deleted': deleted,
    };

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late SyncMerge merge;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    merge = SyncMerge(
      db: db,
      clock: HlcClock(Hlc.initial('local-device')),
      deviceId: 'local-device',
    );
  });
  tearDown(() => db.close());

  Future<int> categoryCount() async =>
      (await db.select(db.categories).get()).length;

  test('rule 1: a new row from one phone is copied', () async {
    await merge.apply(_payload({
      'category': [
        _category(id: 'c1', name: 'Mercado', updatedAt: '001-0000-peer'),
      ],
    }));

    final rows = await db.select(db.categories).get();
    expect(rows.single.id, 'c1');
    expect(rows.single.name, 'Mercado');
  });

  test('rule 2 / rule 5-rename: the greater HLC wins on an edited row',
      () async {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            id: 'c1',
            name: 'Antigo',
            updatedAt: '005-0000-local',
            updatedBy: 'local',
          ),
        );

    // Incoming with a greater HLC wins…
    await merge.apply(_payload({
      'category': [_category(id: 'c1', name: 'Novo', updatedAt: '009-0000-peer')],
    }));
    expect((await db.select(db.categories).get()).single.name, 'Novo');

    // …but an incoming with a smaller HLC is ignored.
    await merge.apply(_payload({
      'category': [_category(id: 'c1', name: 'Ignorado', updatedAt: '002-0000-peer')],
    }));
    expect((await db.select(db.categories).get()).single.name, 'Novo');
  });

  test('rule 3: a deletion travels as deleted = 1', () async {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            id: 'c1',
            name: 'Mercado',
            updatedAt: '005-0000-local',
            updatedBy: 'local',
          ),
        );

    await merge.apply(_payload({
      'category': [
        _category(
            id: 'c1', name: 'Mercado', updatedAt: '009-0000-peer', deleted: 1),
      ],
    }));

    expect((await db.select(db.categories).get()).single.deleted, isTrue);
  });

  group('rule 5: same ticket detected by access_key', () {
    test('the better source (SEFAZ) survives; the loser is neutralized',
        () async {
      // Local copy was scanned by photo (AI); id sorts before the incoming one.
      await db.into(db.receipts).insert(
            ReceiptsCompanion.insert(
              id: 'aaa',
              userId: 'u1',
              source: 'PHOTO',
              extractionSource: 'AI',
              accessKey: const Value('KEY-123'),
              issuedAt: '2026-12-20T10:00:00-03:00',
              totalCents: 1000,
              updatedAt: '005-0000-local',
              updatedBy: 'local',
            ),
          );

      // Incoming is the same ticket read from SEFAZ, with a larger id.
      await merge.apply(_payload({
        'receipt': [
          _receipt(
            id: 'zzz',
            updatedAt: '009-0000-peer',
            accessKey: 'KEY-123',
            extractionSource: 'SEFAZ',
          ),
        ],
      }));

      final rows = await db.select(db.receipts).get();
      final survivor = rows.firstWhere((r) => !r.deleted);
      final loser = rows.firstWhere((r) => r.deleted);
      expect(survivor.id, 'zzz', reason: 'SEFAZ beats AI');
      expect(survivor.accessKey, 'KEY-123');
      expect(loser.id, 'aaa');
      expect(loser.accessKey, isNull, reason: 'freed to respect UNIQUE');
    });

    test('both phones converge on the same survivor', () async {
      // Phone B receives the SEFAZ copy that phone A already holds locally.
      final sefaz = _receipt(
        id: 'zzz',
        updatedAt: '009-0000-a',
        accessKey: 'KEY-123',
        extractionSource: 'SEFAZ',
      );
      final photo = _receipt(
        id: 'aaa',
        updatedAt: '005-0000-b',
        accessKey: 'KEY-123',
        extractionSource: 'AI',
      );

      // Phone A: local = SEFAZ, incoming = photo.
      final dbA = AppDatabase(NativeDatabase.memory());
      final mergeA = SyncMerge(
          db: dbA, clock: HlcClock(Hlc.initial('a')), deviceId: 'a');
      await mergeA.apply(_payload({'receipt': [sefaz]}));
      await mergeA.apply(_payload({'receipt': [photo]}));

      // Phone B: local = photo, incoming = SEFAZ.
      final dbB = AppDatabase(NativeDatabase.memory());
      final mergeB = SyncMerge(
          db: dbB, clock: HlcClock(Hlc.initial('b')), deviceId: 'b');
      await mergeB.apply(_payload({'receipt': [photo]}));
      await mergeB.apply(_payload({'receipt': [sefaz]}));

      for (final database in [dbA, dbB]) {
        final rows = await database.select(database.receipts).get();
        final alive = rows.where((r) => !r.deleted).toList();
        expect(alive.single.id, 'zzz');
        expect(alive.single.accessKey, 'KEY-123');
        await database.close();
      }
    });
  });

  group('category carry-over (T-28, D7)', () {
    // Full HLC text (15-digit physical, 4-hex counter) so it parses.
    String t(int physical, {int counter = 0, String node = 'n'}) =>
        Hlc(physical: physical, counter: counter, nodeId: node).toText();

    Future<ReceiptItem> itemById(AppDatabase d, String id) =>
        (d.select(d.receiptItems)..where((i) => i.id.equals(id))).getSingle();

    test('A→B and B→A converge on the same carried category and HLC', () async {
      final survivorReceipt = _receipt(
          id: 'zzz',
          updatedAt: '009-0000-a',
          accessKey: 'KEY-1',
          extractionSource: 'SEFAZ');
      final survivorItem = _item(
          id: 'is',
          receiptId: 'zzz',
          lineNumber: 1,
          code: 'A',
          categorySource: 'AI',
          categoryId: null,
          updatedAt: t(1000, node: 'a'));
      final loserReceipt = _receipt(
          id: 'aaa',
          updatedAt: '005-0000-b',
          accessKey: 'KEY-1',
          extractionSource: 'AI');
      final loserItem = _item(
          id: 'il',
          receiptId: 'aaa',
          lineNumber: 1,
          code: 'A',
          categorySource: 'USER',
          categoryId: 'chosen',
          updatedAt: t(2000, node: 'b'));

      // Phone A: holds survivor locally, receives the loser.
      final dbA = AppDatabase(NativeDatabase.memory());
      final mergeA =
          SyncMerge(db: dbA, clock: HlcClock(Hlc.initial('a')), deviceId: 'a');
      await mergeA.apply(_payload({
        'receipt': [survivorReceipt],
        'receipt_item': [survivorItem],
      }));
      await mergeA.apply(_payload({
        'receipt': [loserReceipt],
        'receipt_item': [loserItem],
      }));

      // Phone B: holds the loser locally, receives the survivor.
      final dbB = AppDatabase(NativeDatabase.memory());
      final mergeB =
          SyncMerge(db: dbB, clock: HlcClock(Hlc.initial('b')), deviceId: 'b');
      await mergeB.apply(_payload({
        'receipt': [loserReceipt],
        'receipt_item': [loserItem],
      }));
      await mergeB.apply(_payload({
        'receipt': [survivorReceipt],
        'receipt_item': [survivorItem],
      }));

      for (final d in [dbA, dbB]) {
        final survivor = await itemById(d, 'is');
        expect(survivor.categoryId, 'chosen');
        expect(survivor.categorySource, 'USER');
        // Successor of the greater input HLC (the loser's, 2000/b).
        expect(survivor.updatedAt, t(2000, counter: 1, node: 'b'));
      }
      await dbA.close();
      await dbB.close();
    });

    test('re-applying the same payload changes nothing (idempotent)', () async {
      final survivorReceipt = _receipt(
          id: 'zzz',
          updatedAt: '009-0000-a',
          accessKey: 'KEY-1',
          extractionSource: 'SEFAZ');
      final survivorItem = _item(
          id: 'is',
          receiptId: 'zzz',
          lineNumber: 1,
          code: 'A',
          categorySource: 'AI',
          updatedAt: t(1000, node: 'a'));
      final loserReceipt = _receipt(
          id: 'aaa',
          updatedAt: '005-0000-b',
          accessKey: 'KEY-1',
          extractionSource: 'AI');
      final loserItem = _item(
          id: 'il',
          receiptId: 'aaa',
          lineNumber: 1,
          code: 'A',
          categorySource: 'USER',
          categoryId: 'chosen',
          updatedAt: t(2000, node: 'b'));

      // Full-width receipt HLCs so the last-write-wins string comparison on a
      // re-apply matches production (where every HLC is 15-digit).
      survivorReceipt['updated_at'] = t(9000, node: 'a');
      loserReceipt['updated_at'] = t(5000, node: 'b');

      await merge.apply(_payload({
        'receipt': [survivorReceipt],
        'receipt_item': [survivorItem],
      }));
      await merge.apply(_payload({
        'receipt': [loserReceipt],
        'receipt_item': [loserItem],
      }));
      final afterFirst = await itemById(db, 'is');

      // Receiving the same rows again must not re-bump the HLC or category.
      await merge.apply(_payload({
        'receipt': [loserReceipt],
        'receipt_item': [loserItem],
      }));
      final afterSecond = await itemById(db, 'is');

      expect(afterSecond.categoryId, 'chosen');
      expect(afterSecond.updatedAt, afterFirst.updatedAt);
      expect(afterSecond.updatedAt, t(2000, counter: 1, node: 'b'));
    });

    test(
        'interrupted sync: a phone that already merged keeps the category on retry',
        () async {
      // The peer already merged: its surviving item carries the category with
      // the successor HLC. This phone still has the loser locally and now
      // receives that already-merged survivor.
      final survivorReceipt = _receipt(
          id: 'zzz',
          updatedAt: '009-0000-a',
          accessKey: 'KEY-1',
          extractionSource: 'SEFAZ');
      final mergedSurvivorItem = _item(
          id: 'is',
          receiptId: 'zzz',
          lineNumber: 1,
          code: 'A',
          categorySource: 'USER',
          categoryId: 'chosen',
          updatedAt: t(2000, counter: 1, node: 'b'));
      final loserItem = _item(
          id: 'il',
          receiptId: 'aaa',
          lineNumber: 1,
          code: 'A',
          categorySource: 'USER',
          categoryId: 'chosen',
          updatedAt: t(2000, node: 'b'));

      // Local state: the loser receipt and its item.
      await db.into(db.receipts).insert(ReceiptsCompanion.insert(
            id: 'aaa',
            userId: 'u1',
            source: 'PHOTO',
            extractionSource: 'AI',
            accessKey: const Value('KEY-1'),
            issuedAt: '2026-12-20T10:00:00-03:00',
            totalCents: 1000,
            updatedAt: '005-0000-b',
            updatedBy: 'b',
          ));
      await db.customStatement(
        'INSERT INTO receipt_item (${loserItem.keys.join(', ')}) '
        'VALUES (${List.filled(loserItem.length, '?').join(', ')})',
        loserItem.values.toList(),
      );

      await merge.apply(_payload({
        'receipt': [survivorReceipt],
        'receipt_item': [mergedSurvivorItem],
      }));

      final survivor = await itemById(db, 'is');
      expect(survivor.categoryId, 'chosen');
      expect(survivor.updatedAt, t(2000, counter: 1, node: 'b'),
          reason: 'no second bump of the HLC');
    });

    test('the carried HLC outranks both inputs (survived next sync)', () async {
      // Survivor item HLC is greater than the loser USER item HLC.
      final survivorReceipt = _receipt(
          id: 'zzz',
          updatedAt: '009-0000-a',
          accessKey: 'KEY-1',
          extractionSource: 'SEFAZ');
      final survivorItem = _item(
          id: 'is',
          receiptId: 'zzz',
          lineNumber: 1,
          code: 'A',
          categorySource: 'AI',
          categoryId: 'ai',
          updatedAt: t(5000, node: 'a'));
      final loserReceipt = _receipt(
          id: 'aaa',
          updatedAt: '005-0000-b',
          accessKey: 'KEY-1',
          extractionSource: 'AI');
      final loserItem = _item(
          id: 'il',
          receiptId: 'aaa',
          lineNumber: 1,
          code: 'A',
          categorySource: 'USER',
          categoryId: 'chosen',
          updatedAt: t(2000, node: 'b'));

      await merge.apply(_payload({
        'receipt': [survivorReceipt],
        'receipt_item': [survivorItem],
      }));
      await merge.apply(_payload({
        'receipt': [loserReceipt],
        'receipt_item': [loserItem],
      }));

      final survivor = await itemById(db, 'is');
      expect(survivor.categoryId, 'chosen');
      // Successor of the greater input (5000/a), strictly greater than both.
      expect(survivor.updatedAt, t(5000, counter: 1, node: 'a'));
      expect(survivor.updatedAt.compareTo(t(5000, node: 'a')) > 0, isTrue);
      expect(survivor.updatedAt.compareTo(t(2000, node: 'b')) > 0, isTrue);
    });

    test('the item count and ticket total are unchanged by the carry-over',
        () async {
      final survivorReceipt = _receipt(
          id: 'zzz',
          updatedAt: '009-0000-a',
          accessKey: 'KEY-1',
          extractionSource: 'SEFAZ',
          totalCents: 1500);
      final survivorItems = [
        _item(
            id: 'is1',
            receiptId: 'zzz',
            lineNumber: 1,
            code: 'A',
            totalPriceCents: 500,
            categorySource: 'AI',
            updatedAt: t(1000, node: 'a')),
        _item(
            id: 'is2',
            receiptId: 'zzz',
            lineNumber: 2,
            code: 'B',
            totalPriceCents: 1000,
            categorySource: 'AI',
            updatedAt: t(1000, node: 'a')),
      ];
      final loserReceipt = _receipt(
          id: 'aaa',
          updatedAt: '005-0000-b',
          accessKey: 'KEY-1',
          extractionSource: 'AI',
          totalCents: 1500);
      final loserItems = [
        _item(
            id: 'il1',
            receiptId: 'aaa',
            lineNumber: 1,
            code: 'A',
            totalPriceCents: 500,
            categorySource: 'USER',
            categoryId: 'chosen',
            updatedAt: t(2000, node: 'b')),
        _item(
            id: 'il2',
            receiptId: 'aaa',
            lineNumber: 2,
            code: 'B',
            totalPriceCents: 1000,
            categorySource: 'AI',
            updatedAt: t(2000, node: 'b')),
      ];

      await merge.apply(_payload({
        'receipt': [survivorReceipt],
        'receipt_item': survivorItems,
      }));
      await merge.apply(_payload({
        'receipt': [loserReceipt],
        'receipt_item': loserItems,
      }));

      final survivorItemRows = await (db.select(db.receiptItems)
            ..where((i) => i.receiptId.equals('zzz')))
          .get();
      expect(survivorItemRows.length, 2);
      final total =
          survivorItemRows.fold<int>(0, (s, i) => s + i.totalPriceCents);
      expect(total, 1500);
      // Only the hand-picked line carried over.
      expect((await itemById(db, 'is1')).categoryId, 'chosen');
      expect((await itemById(db, 'is2')).categoryId, isNull);
    });

    test('a loser category that cannot be paired is reported (warning)',
        () async {
      final survivorReceipt = _receipt(
          id: 'zzz',
          updatedAt: '009-0000-a',
          accessKey: 'KEY-1',
          extractionSource: 'SEFAZ');
      survivorReceipt['merchant'] = 'Mercado';
      final survivorItem = _item(
          id: 'is',
          receiptId: 'zzz',
          lineNumber: 1,
          code: 'A',
          categorySource: 'AI',
          updatedAt: t(1000, node: 'a'));
      final loserReceipt = _receipt(
          id: 'aaa',
          updatedAt: '005-0000-b',
          accessKey: 'KEY-1',
          extractionSource: 'AI');
      // Different code → cannot pair; hand-picked category is lost.
      final loserItem = _item(
          id: 'il',
          receiptId: 'aaa',
          lineNumber: 9,
          code: 'Z',
          categorySource: 'USER',
          categoryId: 'chosen',
          updatedAt: t(2000, node: 'b'));

      await merge.apply(_payload({
        'receipt': [survivorReceipt],
        'receipt_item': [survivorItem],
      }));
      final outcome = await merge.apply(_payload({
        'receipt': [loserReceipt],
        'receipt_item': [loserItem],
      }));

      expect(outcome.lostCategories.single.count, 1);
      expect(outcome.lostCategories.single.merchant, 'Mercado');
    });
  });

  test('transaction is all-or-nothing: a bad row rolls back the batch',
      () async {
    // A valid category is processed before the invalid receipt (missing the
    // NOT NULL user_id), so a rollback must undo the category insert too.
    final badReceipt = <String, Object?>{
      'id': 'r1',
      'updated_at': '009-0000-peer',
      // user_id deliberately omitted → INSERT fails.
    };

    await expectLater(
      merge.apply(_payload({
        'category': [_category(id: 'c1', name: 'Mercado', updatedAt: '009-0000-peer')],
        'receipt': [badReceipt],
      })),
      throwsA(anything),
    );

    expect(await categoryCount(), 0, reason: 'the whole batch was rolled back');
  });
}
