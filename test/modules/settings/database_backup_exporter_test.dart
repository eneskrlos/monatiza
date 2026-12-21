import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/database/connection.dart';
import 'package:monatiza/modules/settings/data/database_backup_exporter.dart';

/// RF-11: the export produces an encrypted snapshot that opens with the key and
/// keeps the data. Pure Dart + drift native, so no Flutter binding is needed.

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory tempDir;
  late File sourceDb;
  late Directory targetDir;
  late AppDatabase db;

  final key = 'ab' * 32; // 64 hex chars

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('monatiza_backup_test');
    sourceDb = File('${tempDir.path}/monatiza.db');
    targetDir = Directory('${tempDir.path}/out')..createSync();
    db = AppDatabase(openEncryptedDatabaseFile(sourceDb, key));
  });

  tearDown(() async {
    await db.close();
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  test('exports an encrypted snapshot that opens with the key and keeps rows',
      () async {
    await db.customStatement(
      "INSERT INTO sync_peer (device_id, name) VALUES ('d1', 'phone')",
    );

    final exporter = DatabaseBackupExporter(
      database: db,
      sourceFile: () async => sourceDb,
      targetDirectory: () async => targetDir,
      now: () => DateTime(2026, 12, 21, 9, 5),
    );

    final backup = await exporter.export();

    // The file is named and placed as expected.
    expect(backup.fileName, 'monatiza-backup-2026-12-21-0905.db');
    expect(backup.file.parent.path, targetDir.path);
    expect(backup.file.existsSync(), isTrue);
    expect(await backup.file.length(), greaterThan(0));

    // The copy opens with the same key and holds the row (consistent snapshot).
    final restored = AppDatabase(openEncryptedDatabaseFile(backup.file, key));
    final rows =
        await restored.customSelect('SELECT device_id FROM sync_peer').get();
    expect(rows.single.read<String>('device_id'), 'd1');
    await restored.close();
  });

  test('the exported snapshot is encrypted (wrong key cannot open it)',
      () async {
    await db.customStatement(
      "INSERT INTO sync_peer (device_id, name) VALUES ('d1', 'phone')",
    );

    final exporter = DatabaseBackupExporter(
      database: db,
      sourceFile: () async => sourceDb,
      targetDirectory: () async => targetDir,
    );
    final backup = await exporter.export();

    final wrong =
        AppDatabase(openEncryptedDatabaseFile(backup.file, 'cd' * 32));
    await expectLater(
      wrong.customSelect('SELECT * FROM sync_peer').get(),
      throwsA(anything),
    );
    await wrong.close();
  });
}
