import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('migration v1 -> v2 adds receipt.note and keeps existing rows',
      () async {
    final dir = await Directory.systemTemp.createTemp('monatiza_migration');
    final file = File(p.join(dir.path, 'app.db'));
    try {
      // Build the full current schema, then strip receipt.note, to reproduce a
      // v1 database on disk (user_version = 1).
      final src = AppDatabase(NativeDatabase.memory());
      final entities = await src
          .customSelect(
            "SELECT name, type, sql FROM sqlite_master "
            "WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      final statements = <String>[];
      for (final e in entities) {
        final name = e.read<String>('name');
        final type = e.read<String>('type');
        var sql = e.read<String>('sql');
        if (type == 'table' && name == 'receipt') {
          sql = sql.replaceAll(RegExp(r',\s*"note"[^,)]*'), '');
        }
        statements.add(sql);
      }
      await src.close();

      final raw = sqlite3.open(file.path);
      for (final sql in statements) {
        raw.execute(sql);
      }
      raw.execute(
        'INSERT INTO receipt (id, updated_at, updated_by, deleted, user_id, '
        'source, extraction_source, issued_at, total_cents) VALUES '
        "('r1', 'h', 'dev', 0, 'u1', 'MANUAL', 'MANUAL', "
        "'2026-12-19T00:00:00.000-03:00', 1234)",
      );
      raw.execute('PRAGMA user_version = 1');
      raw.close();

      // Opening with drift runs onUpgrade(1, 2).
      final db = AppDatabase(NativeDatabase(file));
      final columns =
          await db.customSelect("PRAGMA table_info('receipt')").get();
      final columnNames =
          columns.map((r) => r.read<String>('name')).toSet();
      expect(columnNames, contains('note'));

      final rows = await db.select(db.receipts).get();
      expect(rows.length, 1);
      expect(rows.single.id, 'r1');
      expect(rows.single.note, isNull);
      expect(rows.single.totalCents, 1234);
      await db.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('migration v2 -> v3 adds receipt_item.line_number (NULL) and keeps data',
      () async {
    final dir = await Directory.systemTemp.createTemp('monatiza_migration');
    final file = File(p.join(dir.path, 'app.db'));
    try {
      final raw = sqlite3.open(file.path);
      for (final sql in await _schema(stripLineNumber: true)) {
        raw.execute(sql);
      }
      _seed(raw);
      raw.execute('PRAGMA user_version = 2');
      raw.close();

      // Opening with drift runs onUpgrade(2, 3).
      final db = AppDatabase(NativeDatabase(file));

      final columns =
          await db.customSelect("PRAGMA table_info('receipt_item')").get();
      final columnNames = columns.map((r) => r.read<String>('name')).toSet();
      expect(columnNames, contains('line_number'));

      // Same tickets, items, categories and totals; line_number is NULL.
      final receipts = await db.select(db.receipts).get();
      expect(receipts.map((r) => r.id).toSet(), {'r1'});
      expect(receipts.single.totalCents, 1234);

      final items = await db.select(db.receiptItems).get();
      expect(items.length, 2);
      expect(items.map((i) => i.description).toList(), ['Café', 'Pão']);
      expect(items.map((i) => i.totalPriceCents).toList(), [500, 734]);
      expect(items.every((i) => i.lineNumber == null), isTrue);
      expect(items.firstWhere((i) => i.description == 'Café').categoryId, 'c1');

      final categories = await db.select(db.categories).get();
      expect(categories.map((c) => c.id).toSet(), {'c1'});
      expect(categories.single.name, 'Mercado');
      await db.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('migration v1 -> v3 adds both note and line_number and keeps data',
      () async {
    final dir = await Directory.systemTemp.createTemp('monatiza_migration');
    final file = File(p.join(dir.path, 'app.db'));
    try {
      final raw = sqlite3.open(file.path);
      for (final sql
          in await _schema(stripNote: true, stripLineNumber: true)) {
        raw.execute(sql);
      }
      _seed(raw);
      raw.execute('PRAGMA user_version = 1');
      raw.close();

      // Opening with drift runs onUpgrade(1, 3): both steps, in order.
      final db = AppDatabase(NativeDatabase(file));

      final receiptCols =
          await db.customSelect("PRAGMA table_info('receipt')").get();
      expect(receiptCols.map((r) => r.read<String>('name')), contains('note'));
      final itemCols =
          await db.customSelect("PRAGMA table_info('receipt_item')").get();
      expect(itemCols.map((r) => r.read<String>('name')),
          contains('line_number'));

      final items = await db.select(db.receiptItems).get();
      expect(items.length, 2);
      expect(items.every((i) => i.lineNumber == null), isTrue);
      expect((await db.select(db.receipts).get()).single.note, isNull);
      await db.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('migration v3 -> v4 adds sync_peer.last_sync_at (NULL) and keeps peers',
      () async {
    final dir = await Directory.systemTemp.createTemp('monatiza_migration');
    final file = File(p.join(dir.path, 'app.db'));
    try {
      final raw = sqlite3.open(file.path);
      for (final sql in await _schema(stripLastSyncAt: true)) {
        raw.execute(sql);
      }
      raw.execute(
        'INSERT INTO sync_peer (device_id, name, last_hlc_sent) VALUES '
        "('peer-1', 'Celular da Ana', 'hlc-9')",
      );
      raw.execute('PRAGMA user_version = 3');
      raw.close();

      // Opening with drift runs onUpgrade(3, 4).
      final db = AppDatabase(NativeDatabase(file));

      final columns =
          await db.customSelect("PRAGMA table_info('sync_peer')").get();
      expect(columns.map((r) => r.read<String>('name')),
          contains('last_sync_at'));

      final peers = await db.select(db.syncPeers).get();
      expect(peers.length, 1);
      expect(peers.single.deviceId, 'peer-1');
      expect(peers.single.name, 'Celular da Ana');
      expect(peers.single.lastHlcSent, 'hlc-9');
      expect(peers.single.lastSyncAt, isNull);
      await db.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('migration v3 -> v4 is idempotent when the column already exists',
      () async {
    final dir = await Directory.systemTemp.createTemp('monatiza_migration');
    final file = File(p.join(dir.path, 'app.db'));
    try {
      final raw = sqlite3.open(file.path);
      for (final sql in await _schema()) {
        raw.execute(sql); // full current schema: last_sync_at already present
      }
      raw.execute(
        'INSERT INTO sync_peer (device_id, name) VALUES ('
        "'peer-1', 'Celular da Ana')",
      );
      raw.execute('PRAGMA user_version = 3');
      raw.close();

      final db = AppDatabase(NativeDatabase(file));
      // Opening must not throw "duplicate column name: last_sync_at".
      final peers = await db.select(db.syncPeers).get();
      expect(peers.single.deviceId, 'peer-1');
      expect(peers.single.lastSyncAt, isNull);
      await db.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('migration v2 -> v3 is idempotent when the column already exists',
      () async {
    // Simulates a crash that added line_number but left user_version = 2: the
    // defensive check must skip the ALTER instead of failing with a duplicate
    // column, and the data must stay intact.
    final dir = await Directory.systemTemp.createTemp('monatiza_migration');
    final file = File(p.join(dir.path, 'app.db'));
    try {
      final raw = sqlite3.open(file.path);
      for (final sql in await _schema()) {
        raw.execute(sql); // full current schema: line_number already present
      }
      _seed(raw);
      raw.execute('PRAGMA user_version = 2');
      raw.close();

      final db = AppDatabase(NativeDatabase(file));
      // Opening must not throw "duplicate column name: line_number".
      final items = await db.select(db.receiptItems).get();
      expect(items.length, 2);
      expect(items.every((i) => i.lineNumber == null), isTrue);
      await db.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });
}

/// Returns the CREATE statements of the current schema, optionally stripping
/// columns to reproduce an older on-disk schema (as in the v1 test above).
Future<List<String>> _schema({
  bool stripNote = false,
  bool stripLineNumber = false,
  bool stripLastSyncAt = false,
}) async {
  final src = AppDatabase(NativeDatabase.memory());
  final entities = await src
      .customSelect(
        "SELECT name, type, sql FROM sqlite_master "
        "WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'",
      )
      .get();
  final statements = <String>[];
  for (final e in entities) {
    final name = e.read<String>('name');
    final type = e.read<String>('type');
    var sql = e.read<String>('sql');
    if (type == 'table' && name == 'receipt' && stripNote) {
      sql = sql.replaceAll(RegExp(r',\s*"note"[^,)]*'), '');
    }
    if (type == 'table' && name == 'receipt_item' && stripLineNumber) {
      sql = sql.replaceAll(RegExp(r',\s*"line_number"[^,)]*'), '');
    }
    if (type == 'table' && name == 'sync_peer' && stripLastSyncAt) {
      sql = sql.replaceAll(RegExp(r',\s*"last_sync_at"[^,)]*'), '');
    }
    statements.add(sql);
  }
  await src.close();
  return statements;
}

/// Inserts one category, one receipt and two items (no line_number column
/// written, so it works against the stripped old schema too).
void _seed(Database raw) {
  raw.execute(
    'INSERT INTO category (id, updated_at, updated_by, deleted, name, active) '
    "VALUES ('c1', 'h', 'dev', 0, 'Mercado', 1)",
  );
  raw.execute(
    'INSERT INTO receipt (id, updated_at, updated_by, deleted, user_id, '
    'source, extraction_source, issued_at, total_cents) VALUES '
    "('r1', 'h', 'dev', 0, 'u1', 'QR', 'SEFAZ', "
    "'2026-12-19T00:00:00.000-03:00', 1234)",
  );
  raw.execute(
    'INSERT INTO receipt_item (id, updated_at, updated_by, deleted, '
    'receipt_id, description, quantity, unit, unit_price_cents, '
    'total_price_cents, category_id, category_source) VALUES '
    "('i1', 'h', 'dev', 0, 'r1', 'Café', 1, 'UN', 500, 500, 'c1', 'USER')",
  );
  raw.execute(
    'INSERT INTO receipt_item (id, updated_at, updated_by, deleted, '
    'receipt_id, description, quantity, unit, unit_price_cents, '
    'total_price_cents, category_source) VALUES '
    "('i2', 'h', 'dev', 0, 'r1', 'Pão', 1, 'UN', 734, 734, 'APP')",
  );
}
