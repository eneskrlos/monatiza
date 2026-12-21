import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:monatiza/core/database/connection.dart';
import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/modules/settings/data/backup_sharer.dart';
import 'package:monatiza/modules/settings/data/database_backup_exporter.dart';
import 'package:monatiza/modules/settings/domain/backup_exporter.dart';

/// Exports the encrypted database as a shareable snapshot (RF-11).
final backupExporterProvider = Provider<BackupExporter>((ref) {
  return DatabaseBackupExporter(
    database: ref.watch(appDatabaseProvider),
    sourceFile: () async => File(
      p.join(
        (await getApplicationDocumentsDirectory()).path,
        kDatabaseFileName,
      ),
    ),
    targetDirectory: getTemporaryDirectory,
  );
});

/// Opens the system share sheet for a backup file (RF-11).
final backupSharerProvider = Provider<BackupSharer>((ref) {
  return SharePlusBackupSharer();
});
