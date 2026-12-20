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
}
