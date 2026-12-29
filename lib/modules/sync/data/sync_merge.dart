import 'package:drift/drift.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/sync/data/sync_payload.dart';
import 'package:monatiza/modules/sync/domain/category_carry_over.dart';
import 'package:monatiza/modules/sync/domain/lost_category_warning.dart';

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
///
/// Hand-picked categories carry over (T-28, D7): after every receipt has been
/// de-duplicated and all `receipt_item` rows are in place, a second pass copies
/// the loser's hand-picked (`category_source == USER`) categories onto the
/// matching survivor items. See [CategoryCarryOver].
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

  /// Applies [incoming] in one transaction. The outcome carries the new receive
  /// watermark (the greatest incoming `updated_at`, or null if empty) and any
  /// hand-picked categories that a receipt merge could not keep (T-28, D7).
  Future<MergeOutcome> apply(SyncPayload incoming) {
    return _database.transaction(() async {
      String? maxSeen;
      // Survivor/loser id pairs from receipt de-duplication, resolved after the
      // main loop so every receipt_item row is already in the database.
      final dedups = <_DedupPair>[];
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
            final pair = await _mergeReceipt(row);
            if (pair != null) dedups.add(pair);
          } else {
            await _mergeByIdHlc(table, row);
          }
        }
      }

      final warnings = <LostCategoryWarning>[];
      for (final pair in dedups) {
        final warning = await _carryOverCategories(pair);
        if (warning != null) warnings.add(warning);
      }
      return MergeOutcome(watermark: maxSeen, lostCategories: warnings);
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

  /// Merges one receipt row. Returns the survivor/loser pair when it de-duplicated
  /// two receipts with the same access key (for the deferred category carry-over),
  /// or null otherwise.
  Future<_DedupPair?> _mergeReceipt(Map<String, Object?> row) async {
    final id = row['id'] as String;
    final incomingHlc = row['updated_at'] as String;

    final localHlc = await _localHlc('receipt', id);
    if (localHlc != null) {
      // Same receipt id → last-write-wins (edit / delete). access_key never
      // changes after creation, so an update cannot introduce a new collision.
      if (incomingHlc.compareTo(localHlc) > 0) await _update('receipt', row);
      return null;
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
          return _DedupPair(survivorId: id, loserId: otherId);
        } else {
          // Incoming loses: store it already neutralized so both phones converge
          // on the same survivor without a UNIQUE(access_key) clash.
          final loser = Map<String, Object?>.from(row)
            ..['deleted'] = 1
            ..['access_key'] = null
            ..['updated_at'] = _hlc.issue()
            ..['updated_by'] = _ownDeviceId;
          await _insert('receipt', loser);
          return _DedupPair(survivorId: otherId, loserId: id);
        }
      }
    }

    await _insert('receipt', row);
    return null;
  }

  /// Copies the loser receipt's hand-picked categories onto the matching
  /// survivor items (T-28, D7). Runs after the whole table loop, so both
  /// receipts' items are already in the database. Returns a warning when some
  /// hand-picked category could not be kept, else null.
  Future<LostCategoryWarning?> _carryOverCategories(_DedupPair pair) async {
    final survivorItems = await _loadItems(pair.survivorId);
    final loserItems = await _loadItems(pair.loserId);

    final plan = const CategoryCarryOver().compute(
      survivorItems: survivorItems,
      loserItems: loserItems,
    );

    for (final update in plan.updates) {
      await _database.customStatement(
        'UPDATE receipt_item SET category_id = ?, category_source = ?, '
        'updated_at = ?, updated_by = ? WHERE id = ?',
        [
          update.categoryId,
          'USER',
          update.updatedAt,
          update.updatedBy,
          update.itemId,
        ],
      );
    }

    if (plan.lostCount == 0) return null;

    final receipt = await _database.customSelect(
      'SELECT merchant, issued_at FROM receipt WHERE id = ?',
      variables: [Variable<String>(pair.survivorId)],
    ).getSingleOrNull();
    return LostCategoryWarning(
      merchant: receipt?.data['merchant'] as String?,
      issuedAt: receipt?.data['issued_at'] as String? ?? '',
      count: plan.lostCount,
    );
  }

  Future<List<ItemSnapshot>> _loadItems(String receiptId) async {
    final rows = await _database.customSelect(
      'SELECT id, line_number, code, quantity, total_price_cents, '
      'category_id, category_source, updated_at FROM receipt_item '
      'WHERE receipt_id = ? AND deleted = 0',
      variables: [Variable<String>(receiptId)],
    ).get();
    return [
      for (final r in rows)
        ItemSnapshot(
          id: r.data['id'] as String,
          lineNumber: r.data['line_number'] as int?,
          code: r.data['code'] as String?,
          quantity: (r.data['quantity'] as num).toDouble(),
          totalPriceCents: r.data['total_price_cents'] as int,
          categoryId: r.data['category_id'] as String?,
          categorySource: r.data['category_source'] as String? ?? '',
          updatedAt: r.data['updated_at'] as String,
        ),
    ];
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

/// The result of [SyncMerge.apply].
class MergeOutcome {
  const MergeOutcome({required this.watermark, required this.lostCategories});

  /// The greatest incoming `updated_at` (new receive watermark), or null when
  /// nothing was received.
  final String? watermark;

  /// Hand-picked categories a receipt merge could not keep (T-28, D7).
  final List<LostCategoryWarning> lostCategories;
}

/// A receipt de-duplication result: [survivorId] kept, [loserId] discarded.
class _DedupPair {
  const _DedupPair({required this.survivorId, required this.loserId});
  final String survivorId;
  final String loserId;
}
