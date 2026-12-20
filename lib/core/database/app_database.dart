import 'package:drift/drift.dart';

import 'package:monatiza/core/database/connection.dart';
import 'package:monatiza/core/database/tables.dart';

part 'app_database.g.dart';

/// The app's encrypted SQLite database (doc/plan.md section 5).
@DriftDatabase(
  tables: [
    Users,
    Categories,
    Receipts,
    ReceiptItems,
    ProductCatalogs,
    CategoryRules,
    AiUsages,
    SyncPeers,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// Creates the database over an explicit executor (used by tests).
  AppDatabase(super.executor);

  /// Opens the encrypted on-device database, loading the key via [loadKey].
  AppDatabase.open(Future<String> Function() loadKey)
      : super(openEncryptedDatabase(loadKey));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          // v1 -> v2: add receipt.note for manual-expense notes (RF-06, D-43).
          if (from < 2) {
            await m.addColumn(receipts, receipts.note);
          }
        },
      );
}
