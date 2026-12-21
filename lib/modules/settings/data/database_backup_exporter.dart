import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/modules/settings/domain/backup_exporter.dart';

/// Exports the live database as an encrypted snapshot (RF-11).
///
/// Before copying it flushes the write-ahead log into the main file
/// (`PRAGMA wal_checkpoint(TRUNCATE)`) so the copy is a consistent,
/// self-contained snapshot, then copies the encrypted file to [targetDirectory]
/// under a timestamped name. The source and target are injected so the logic is
/// testable without path_provider.
class DatabaseBackupExporter implements BackupExporter {
  DatabaseBackupExporter({
    required AppDatabase database,
    required Future<File> Function() sourceFile,
    required Future<Directory> Function() targetDirectory,
    DateTime Function() now = DateTime.now,
  })  : _db = database,
        _source = sourceFile,
        _targetDir = targetDirectory,
        _clock = now;

  final AppDatabase _db;
  final Future<File> Function() _source;
  final Future<Directory> Function() _targetDir;
  final DateTime Function() _clock;

  @override
  Future<BackupFile> export() async {
    // Flush the WAL into the main database file so the copy is consistent.
    await _db.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');

    final source = await _source();
    final directory = await _targetDir();
    final name = _fileName(_clock());
    final destination = File(p.join(directory.path, name));
    await source.copy(destination.path);
    return BackupFile(file: destination, fileName: name);
  }

  String _fileName(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    final date = '${t.year}-${two(t.month)}-${two(t.day)}';
    final time = '${two(t.hour)}${two(t.minute)}';
    return 'monatiza-backup-$date-$time.db';
  }
}
