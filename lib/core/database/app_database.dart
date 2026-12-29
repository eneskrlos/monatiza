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
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          // A direct v1 -> v3 upgrade runs both steps in order.
          // v1 -> v2: add receipt.note for manual-expense notes (RF-06, D-43).
          if (from < 2) {
            await m.addColumn(receipts, receipts.note);
          }
          // v2 -> v3: add receipt_item.line_number (T-25, D-75). drift does not
          // wrap onUpgrade in a transaction (some pragmas can't run in one), so
          // we open one explicitly. ADD COLUMN does not touch foreign keys, so
          // it is safe inside the transaction. The step is defensive: it skips
          // the ALTER when the column already exists, covering a crash that
          // added the column but did not bump user_version (drift has no
          // column-exists helper).
          if (from < 3) {
            await transaction(() async {
              if (!await _hasColumn('receipt_item', 'line_number')) {
                await m.addColumn(receiptItems, receiptItems.lineNumber);
              }
            });
          }
          // v3 -> v4: add sync_peer.last_sync_at for the pairing status (T-26).
          // Device-local table, no foreign keys; defensive like the v3 step.
          if (from < 4) {
            await transaction(() async {
              if (!await _hasColumn('sync_peer', 'last_sync_at')) {
                await m.addColumn(syncPeers, syncPeers.lastSyncAt);
              }
            });
          }
        },
      );

  /// True when [table] already has [column] (via `PRAGMA table_info`). Keeps the
  /// v3 migration idempotent (T-25).
  Future<bool> _hasColumn(String table, String column) async {
    final rows = await customSelect("PRAGMA table_info('$table')").get();
    return rows.any((r) => r.read<String>('name') == column);
  }
}
