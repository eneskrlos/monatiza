import 'package:share_plus/share_plus.dart';

import 'package:monatiza/modules/settings/domain/backup_exporter.dart';

/// Hands a [BackupFile] to the system share sheet (RF-11). Opening the Android
/// share sheet lets the user pick where the backup goes (Drive, e-mail, Files…).
abstract interface class BackupSharer {
  Future<void> share(BackupFile backup);
}

/// The ONLY file that touches `share_plus`, so swapping the share mechanism
/// later changes this file alone.
class SharePlusBackupSharer implements BackupSharer {
  @override
  Future<void> share(BackupFile backup) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(backup.file.path, mimeType: 'application/octet-stream'),
        ],
        subject: backup.fileName,
      ),
    );
  }
}
