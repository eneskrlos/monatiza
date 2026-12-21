import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';

/// The synced tables (RF-10.4). Mirrors the list in `core/sync/hlc_clock.dart`
/// and §5 of the plan: every data table carries the common columns
/// (`id`, `updated_at`, `updated_by`, `deleted`). `sync_peer` is local
/// bookkeeping and is NOT synced.
const List<String> kSyncedTables = <String>[
  'user',
  'category',
  'receipt',
  'receipt_item',
  'product_catalog',
  'category_rule',
  'ai_usage',
];

/// A batch of rows to exchange between the two phones. Keyed by table name; each
/// row is a map from SQL column name to value (text/int/null), exactly as read
/// with `SELECT *`. Transport-only: the merge rules live in [SyncMerge].
class SyncPayload {
  const SyncPayload(this.rows);

  SyncPayload.empty()
      : rows = {for (final t in kSyncedTables) t: const <Map<String, Object?>>[]};

  final Map<String, List<Map<String, Object?>>> rows;

  /// Total number of rows across all tables.
  int get rowCount =>
      rows.values.fold(0, (sum, list) => sum + list.length);

  /// The greatest `updated_at` across every row, or null when empty. HLC text is
  /// lexicographically ordered = chronological (D-30).
  String? maxUpdatedAt() {
    String? max;
    for (final list in rows.values) {
      for (final row in list) {
        final updatedAt = row['updated_at'];
        if (updatedAt is String && (max == null || updatedAt.compareTo(max) > 0)) {
          max = updatedAt;
        }
      }
    }
    return max;
  }

  Map<String, Object?> toJson() => {'tables': rows};

  /// Parses a payload received over the wire. Throws [SyncProtocolException] on a
  /// malformed shape (the channel is authenticated, so this guards against bugs,
  /// not attackers).
  factory SyncPayload.fromJson(Map<String, Object?> json) {
    final tables = json['tables'];
    if (tables is! Map) {
      throw const SyncProtocolException('payload has no tables');
    }
    final out = <String, List<Map<String, Object?>>>{};
    for (final table in kSyncedTables) {
      final value = tables[table];
      if (value == null) {
        out[table] = const <Map<String, Object?>>[];
        continue;
      }
      if (value is! List) {
        throw SyncProtocolException('table $table is not a list');
      }
      out[table] = [
        for (final row in value)
          if (row is Map)
            row.cast<String, Object?>()
          else
            throw SyncProtocolException('row in $table is not an object'),
      ];
    }
    return SyncPayload(out);
  }
}
