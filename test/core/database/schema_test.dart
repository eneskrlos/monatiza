import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  const syncedTables = <String>[
    'user',
    'category',
    'receipt',
    'receipt_item',
    'product_catalog',
    'category_rule',
    'ai_usage',
  ];

  test('creates the 8 tables of the schema', () async {
    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master "
          "WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    final names = rows.map((r) => r.read<String>('name')).toSet();

    expect(
      names,
      containsAll(<String>[...syncedTables, 'sync_peer']),
    );
  });

  test('every synced table has the four common columns', () async {
    for (final table in syncedTables) {
      final cols = await db.customSelect("PRAGMA table_info('$table')").get();
      final colNames = cols.map((r) => r.read<String>('name')).toSet();
      expect(
        colNames,
        containsAll(<String>['id', 'updated_at', 'updated_by', 'deleted']),
        reason: 'table $table is missing a common column',
      );
    }
  });

  test('creates the indexes used instead of foreign keys', () async {
    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index'",
        )
        .get();
    final names = rows.map((r) => r.read<String>('name')).toSet();

    expect(
      names,
      containsAll(<String>[
        'idx_receipt_item_receipt_id',
        'idx_receipt_item_category_id',
        'idx_category_parent_id',
        'idx_receipt_user_id',
      ]),
    );
  });

  test('sync_peer is local and has no common columns', () async {
    final cols = await db.customSelect("PRAGMA table_info('sync_peer')").get();
    final colNames = cols.map((r) => r.read<String>('name')).toSet();

    expect(colNames, contains('device_id'));
    expect(colNames.contains('updated_at'), isFalse);
    expect(colNames.contains('deleted'), isFalse);
  });
}
