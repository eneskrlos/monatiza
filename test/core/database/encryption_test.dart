import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/database/connection.dart';

void main() {
  late Directory tempDir;
  late File dbFile;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('monatiza_enc_test');
    dbFile = File('${tempDir.path}/enc.db');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  final goodKey = 'a1' * 32; // 64 hex chars
  final wrongKey = 'b2' * 32;

  test('the database cannot be opened without the correct key', () async {
    // Create the encrypted database and write a row.
    final creator = AppDatabase(openEncryptedDatabaseFile(dbFile, goodKey));
    await creator.customStatement(
      "INSERT INTO sync_peer (device_id, name) VALUES ('d1', 'phone')",
    );
    await creator.close();

    // Reopening with the wrong key must fail.
    final wrong = AppDatabase(openEncryptedDatabaseFile(dbFile, wrongKey));
    await expectLater(
      wrong.customSelect('SELECT * FROM sync_peer').get(),
      throwsA(anything),
    );
    await wrong.close();

    // Reopening with the correct key works and reads the row back.
    final good = AppDatabase(openEncryptedDatabaseFile(dbFile, goodKey));
    final rows = await good.customSelect('SELECT device_id FROM sync_peer').get();
    expect(rows.single.read<String>('device_id'), 'd1');
    await good.close();
  });
}
