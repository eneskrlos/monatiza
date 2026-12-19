import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/security/database_key_store.dart';

/// Secure store for the database encryption key.
final databaseKeyStoreProvider = Provider<DatabaseKeyStore>((ref) {
  return DatabaseKeyStore();
});

/// The app's encrypted database. Dependency injection via Riverpod (D-23).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final keyStore = ref.watch(databaseKeyStoreProvider);
  final database = AppDatabase.open(keyStore.getOrCreateKey);
  ref.onDispose(database.close);
  return database;
});
