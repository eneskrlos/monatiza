import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/database/connection.dart';
import 'package:monatiza/core/database/database_locked_exception.dart';
import 'package:monatiza/core/security/database_key_store.dart';

/// Secure store for the database encryption key.
final databaseKeyStoreProvider = Provider<DatabaseKeyStore>((ref) {
  return DatabaseKeyStore();
});

/// Resolves the database encryption key with a data-safety policy (D-80):
///
/// - key present in secure storage → use it;
/// - no key **and no database file** → fresh install → create and persist one;
/// - no key **but the database file exists** → throw [DatabaseLockedException]
///   (never create a key over existing encrypted data — it would brick it);
/// - the read itself fails (decrypt/transient error) → throw
///   [DatabaseLockedException] (never overwrite a key we failed to read).
///
/// So a key is generated **only** when there is no database yet.
Future<String> resolveDatabaseKey({
  required Future<String?> Function() readKey,
  required Future<String> Function() createKey,
  required Future<bool> Function() databaseExists,
}) async {
  String? existing;
  try {
    existing = await readKey();
  } catch (_) {
    throw const DatabaseLockedException();
  }
  if (existing != null && existing.isNotEmpty) return existing;
  if (await databaseExists()) {
    throw const DatabaseLockedException();
  }
  return createKey();
}

/// The resolved database key. Errors with [DatabaseLockedException] when the
/// data exists but the key is gone/unreadable, so the UI can show a
/// "nothing was erased" screen and let the user retry (invalidate this
/// provider). Resolved once at startup before the database is used.
final databaseKeyProvider = FutureProvider<String>((ref) async {
  final store = ref.watch(databaseKeyStoreProvider);
  return resolveDatabaseKey(
    readKey: store.readKey,
    createKey: store.createKey,
    databaseExists: () async => (await databaseFileLocation()).exists(),
  );
});

/// The app's encrypted database. Dependency injection via Riverpod (D-23).
///
/// Opens with the key resolved by [databaseKeyProvider]; the startup gate in
/// `app.dart` waits for that key before any screen touches the database.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database =
      AppDatabase.open(() => ref.read(databaseKeyProvider.future));
  ref.onDispose(database.close);
  return database;
});
