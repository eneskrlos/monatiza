import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Default file name of the encrypted database.
const String kDatabaseFileName = 'monatiza.db';

/// Opens the encrypted database file, applying the key with `PRAGMA key`.
///
/// The key is read lazily (inside the async opener) via [loadKey], so callers
/// can wire an async source such as flutter_secure_storage without blocking.
///
/// Encryption is provided by SQLite3MultipleCiphers, bundled through the
/// `sqlite3` build hook (see pubspec.yaml). The key is a 32-byte random value
/// in hex, kept in secure storage — never hardcoded.
LazyDatabase openEncryptedDatabase(Future<String> Function() loadKey) {
  return LazyDatabase(() async {
    final keyHex = await loadKey();
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, kDatabaseFileName));
    return _openEncryptedFile(file, keyHex);
  });
}

/// Opens an encrypted database at an explicit [file]. Used by tests.
QueryExecutor openEncryptedDatabaseFile(File file, String keyHex) =>
    _openEncryptedFile(file, keyHex);

QueryExecutor _openEncryptedFile(File file, String keyHex) {
  return NativeDatabase.createInBackground(
    file,
    setup: (rawDb) {
      // PRAGMA key must be the first statement, before any other access.
      rawDb.execute("PRAGMA key = '${_escape(keyHex)}';");
    },
  );
}

/// Doubles single quotes so the key can be used safely inside the pragma.
String _escape(String value) => value.replaceAll("'", "''");
