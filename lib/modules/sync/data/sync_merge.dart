import 'package:drift/drift.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/sync/data/sync_payload.dart';

/// Merges rows received from the other phone into the local database (RF-10.5).
///
/// Everything is applied inside a single transaction — all-or-nothing — so a
/// failure leaves the database untouched and the sync watermark unadvanced.
///
/// The five rules of the plan:
///  * new row on one phone → inserted;
///  * same row edited on both → the greater `updated_at` (HLC) wins;
///  * deleted row → travels as a normal row with `deleted = 1` (rule above);
///  * category renamed on both → HLC wins (same id, seeded in D-39);
///  * same ticket on both → detected by `access_key`; one survives (see below).
///
/// Receipt de-duplication (confirmed by Ernes): two `receipt` rows with
/// different ids but the same `access_key` are the same purchase scanned on each
/// phone. The survivor is the one with the better `extraction_source`
/// (SEFAZ > AI > APP_OCR > MANUAL), breaking ties by the smaller id — a total
/// order both phones compute identically, so they converge. The loser is logically
/// deleted and its `access_key` cleared (the column is UNIQUE, so the two cannot
/// coexist; SQLite allows many NULLs). Reports already exclude items whose receipt
/// is `deleted` (D-62), so the loser's items drop out without extra work.
class SyncMerge {
  SyncMerge({
    required AppDatabase db,
    required HlcClock clock,
    required String deviceId,
  })  : _database = db,
        _hlc = clock,
        _ownDeviceId = deviceId;

  final AppDatabase _database;
  final HlcClock _hlc;
  final String _ownDeviceId;

  /// Applies [incoming] in one transaction. Returns the greatest `updated_at`
  /// among the incoming rows (the new receive watermark), or null if empty.
  Future<String?> apply(SyncPayload incoming) {
    return _database.transaction(() async {
      String? maxSeen;
      for (final table in kSyncedTables) {
        final list = incoming.rows[table];
        if (list == null) continue;
        for (final row in list) {
          final updatedAt = row['updated_at'];
          if (updatedAt is String &&
              (maxSeen == null || updatedAt.compareTo(maxSeen) > 0)) {
            maxSeen = updatedAt;
          }
          if (table == 'receipt') {
            await _mergeReceipt(row);
          } else {
            await _mergeByIdHlc(table, row);
          }
        }
      }
      return maxSeen;
    });
  }

  /// Plain last-write-wins by id for every table except `receipt`.
  Future<void> _mergeByIdHlc(String table, Map<String, Object?> row) async {
    final id = row['id'] as String;
    final incomingHlc = row['updated_at'] as String;
    final localHlc = await _localHlc(table, id);
    if (localHlc == null) {
      await _insert(table, row);
    } else if (incomingHlc.compareTo(localHlc) > 0) {
      await _update(table, row);
    }
    // else: our copy is newer or equal — ignore.
  }

  Future<void> _mergeReceipt(Map<String, Object?> row) async {
    final id = row['id'] as String;
    final incomingHlc = row['updated_at'] as String;

    final localHlc = await _localHlc('receipt', id);
    if (localHlc != null) {
      // Same receipt id → last-write-wins (edit / delete). access_key never
      // changes after creation, so an update cannot introduce a new collision.
      if (incomingHlc.compareTo(localHlc) > 0) await _update('receipt', row);
      return;
    }

    final accessKey = row['access_key'];
    if (accessKey is String && accessKey.isNotEmpty) {
      final other = await _database.customSelect(
        'SELECT id, extraction_source FROM receipt '
        'WHERE access_key = ? AND id != ?',
        variables: [Variable<String>(accessKey), Variable<String>(id)],
      ).getSingleOrNull();
      if (other != null) {
        final otherId = other.data['id'] as String;
        final otherSource = other.data['extraction_source'] as String? ?? '';
        final incomingSource = row['extraction_source'] as String? ?? '';
        final incomingWins = _survivorIsIncoming(
          incomingId: id,
          incomingSource: incomingSource,
          otherId: otherId,
          otherSource: otherSource,
        );
        if (incomingWins) {
          await _neutralizeReceipt(otherId); // local copy loses
          await _insert('receipt', row);
        } else {
          // Incoming loses: store it already neutralized so both phones converge
          // on the same survivor without a UNIQUE(access_key) clash.
          final loser = Map<String, Object?>.from(row)
            ..['deleted'] = 1
            ..['access_key'] = null
            ..['updated_at'] = _hlc.issue()
            ..['updated_by'] = _ownDeviceId;
          await _insert('receipt', loser);
        }
        return;
      }
    }

    await _insert('receipt', row);
  }

  bool _survivorIsIncoming({
    required String incomingId,
    required String incomingSource,
    required String otherId,
    required String otherSource,
  }) {
    final incomingRank = _sourceRank(incomingSource);
    final otherRank = _sourceRank(otherSource);
    if (incomingRank != otherRank) return incomingRank < otherRank;
    return incomingId.compareTo(otherId) < 0;
  }

  int _sourceRank(String source) => switch (source) {
        'SEFAZ' => 0,
        'AI' => 1,
        'APP_OCR' => 2,
        'MANUAL' => 3,
        _ => 4,
      };

  Future<void> _neutralizeReceipt(String id) async {
    await _database.customStatement(
      'UPDATE receipt SET deleted = 1, access_key = NULL, '
      'updated_at = ?, updated_by = ? WHERE id = ?',
      [_hlc.issue(), _ownDeviceId, id],
    );
  }

  Future<String?> _localHlc(String table, String id) async {
    final row = await _database.customSelect(
      'SELECT updated_at FROM $table WHERE id = ?',
      variables: [Variable<String>(id)],
    ).getSingleOrNull();
    return row?.data['updated_at'] as String?;
  }

  Future<void> _insert(String table, Map<String, Object?> row) async {
    final columns = row.keys.toList();
    final placeholders = List.filled(columns.length, '?').join(', ');
    await _database.customStatement(
      'INSERT INTO $table (${columns.join(', ')}) VALUES ($placeholders)',
      [for (final c in columns) row[c]],
    );
  }

  Future<void> _update(String table, Map<String, Object?> row) async {
    final columns = row.keys.where((c) => c != 'id').toList();
    final assignments = columns.map((c) => '$c = ?').join(', ');
    await _database.customStatement(
      'UPDATE $table SET $assignments WHERE id = ?',
      [for (final c in columns) row[c], row['id']],
    );
  }
}
