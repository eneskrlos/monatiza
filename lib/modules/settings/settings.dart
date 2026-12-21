/// Public API of the settings module.
///
/// Only this file may be imported by other modules. T-16 adds the encrypted
/// backup export (RF-11); the full Settings screen is T-17.
library;

export 'domain/backup_exporter.dart' show BackupExporter, BackupFile;
export 'presentation/backup_providers.dart'
    show backupExporterProvider, backupSharerProvider;
export 'presentation/backup_screen.dart' show BackupScreen;
export 'presentation/config_screen.dart' show ConfigScreen;
