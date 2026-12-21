import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

/// Drift-backed [SyncPeerStore] over the `sync_peer` table.
class SyncPeerStoreDrift implements SyncPeerStore {
  const SyncPeerStoreDrift(this._db);

  final AppDatabase _db;

  @override
  Future<void> recordPeer(String deviceId) async {
    final existing = await (_db.select(_db.syncPeers)
          ..where((t) => t.deviceId.equals(deviceId)))
        .getSingleOrNull();
    if (existing != null) return; // keep any name set in Settings (T-17, D-63)
    await _db.into(_db.syncPeers).insert(
          SyncPeersCompanion.insert(
            deviceId: deviceId,
            name: deviceId, // provisional until Settings (T-17)
          ),
        );
  }

  @override
  Future<List<String>> peerIds() async {
    final rows = await _db.select(_db.syncPeers).get();
    return [for (final r in rows) r.deviceId];
  }
}
