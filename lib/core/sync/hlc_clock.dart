import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc.dart';

/// A live Hybrid Logical Clock for this device.
///
/// It holds the current [Hlc] in memory and hands out a strictly greater one on
/// every local write ([issue]). It never goes backwards, even across restarts,
/// because it is initialised from the greatest `updated_at` already stored in
/// the database (see [createHlcClock]).
class HlcClock {
  HlcClock(Hlc initial) : _current = initial;

  Hlc _current;

  /// The last value handed out (or the initial one, before any [issue]).
  Hlc get current => _current;

  /// Advances the clock for a local event and returns the new value as the text
  /// stored in `updated_at`.
  String issue({DateTime? wallTime}) {
    _current = _current.increment(wallTime: wallTime);
    return _current.toText();
  }

  /// Merges a timestamp received from the other device, keeping this node's id.
  void witness(Hlc remote, {DateTime? wallTime}) {
    _current = _current.receive(remote, wallTime: wallTime);
  }
}

/// Synced tables carry an `updated_at` column (doc/memory.md). `sync_peer` is
/// local bookkeeping and is excluded.
const List<String> _syncedTables = <String>[
  'user',
  'category',
  'receipt',
  'receipt_item',
  'product_catalog',
  'category_rule',
  'ai_usage',
];

/// Builds an [HlcClock] for [deviceId], seeded so it is never behind any
/// timestamp already present in [db]. If the database holds no rows yet, it
/// starts from the current wall time.
Future<HlcClock> createHlcClock(
  AppDatabase db,
  String deviceId, {
  DateTime? wallTime,
}) async {
  var start = Hlc.initial(deviceId, wallTime: wallTime);
  final storedText = await _maxUpdatedAt(db);
  if (storedText != null) {
    try {
      start = start.receive(Hlc.parse(storedText), wallTime: wallTime);
    } on HlcException {
      // Ignore an unparseable stored value and keep the wall-time start.
    }
  }
  return HlcClock(start);
}

/// Returns the greatest `updated_at` across every synced table, or null when
/// they are all empty.
Future<String?> _maxUpdatedAt(AppDatabase db) async {
  final unions = _syncedTables
      .map((t) => 'SELECT MAX(updated_at) AS u FROM $t')
      .join(' UNION ALL ');
  final row = await db
      .customSelect('SELECT MAX(u) AS m FROM ($unions);')
      .getSingleOrNull();
  return row?.data['m'] as String?;
}
