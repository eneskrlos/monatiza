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
