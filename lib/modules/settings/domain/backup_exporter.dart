import 'dart:io';

/// A backup file ready to be shared (RF-11). [file] is an encrypted snapshot of
/// the database; [fileName] is the suggested name shown to the user.
class BackupFile {
  const BackupFile({required this.file, required this.fileName});

  final File file;
  final String fileName;
}

/// Produces an encrypted copy of the database for the user to keep or share
/// (RF-11). The copy is the database file as stored on disk — already encrypted
/// by SQLite3MultipleCiphers — so the bytes never leave the device in the clear.
abstract interface class BackupExporter {
  Future<BackupFile> export();
}
