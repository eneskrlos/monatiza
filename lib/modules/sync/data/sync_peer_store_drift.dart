import 'package:drift/drift.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

/// Drift-backed [SyncPeerStore] over the `sync_peer` table.
class SyncPeerStoreDrift implements SyncPeerStore {
  const SyncPeerStoreDrift(this._db);

  final AppDatabase _db;

  @override
  Future<void> recordPeer(String deviceId) async {
    final existing = await _row(deviceId);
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

  @override
  Future<List<SyncPeerInfo>> peers() async {
    final rows = await _db.select(_db.syncPeers).get();
    return [for (final r in rows) _toInfo(r)];
  }

  @override
  Stream<List<SyncPeerInfo>> watchPeers() {
    return _db.select(_db.syncPeers).watch().map(
          (rows) => [for (final r in rows) _toInfo(r)],
        );
  }

  @override
  Future<void> markSynced(String deviceId, String isoAt) async {
    final existing = await _row(deviceId);
    if (existing == null) {
      await _db.into(_db.syncPeers).insert(
            SyncPeersCompanion.insert(
              deviceId: deviceId,
              name: deviceId,
              lastSyncAt: Value(isoAt),
            ),
          );
      return;
    }
    await (_db.update(_db.syncPeers)
          ..where((t) => t.deviceId.equals(deviceId)))
        .write(SyncPeersCompanion(lastSyncAt: Value(isoAt)));
  }

  SyncPeerInfo _toInfo(SyncPeer r) =>
      (deviceId: r.deviceId, name: r.name, lastSyncAt: r.lastSyncAt);

  @override
  Future<void> rename(String deviceId, String name) async {
    await (_db.update(_db.syncPeers)
          ..where((t) => t.deviceId.equals(deviceId)))
        .write(SyncPeersCompanion(name: Value(name)));
  }

  @override
  Future<String?> lastHlcSent(String deviceId) async =>
      (await _row(deviceId))?.lastHlcSent;

  @override
  Future<String?> lastHlcReceived(String deviceId) async =>
      (await _row(deviceId))?.lastHlcReceived;

  @override
  Future<void> advanceSent(String deviceId, String hlc) =>
      _advance(deviceId, hlc, sent: true);

  @override
  Future<void> advanceReceived(String deviceId, String hlc) =>
      _advance(deviceId, hlc, sent: false);

  Future<SyncPeer?> _row(String deviceId) => (_db.select(_db.syncPeers)
        ..where((t) => t.deviceId.equals(deviceId)))
      .getSingleOrNull();

  /// Moves a watermark forward only (lexicographic HLC order = chronological,
  /// D-30). Ensures the peer row exists first.
  Future<void> _advance(String deviceId, String hlc, {required bool sent}) async {
    final existing = await _row(deviceId);
    if (existing == null) {
      await _db.into(_db.syncPeers).insert(
            SyncPeersCompanion.insert(
              deviceId: deviceId,
              name: deviceId,
              lastHlcSent: Value(sent ? hlc : null),
              lastHlcReceived: Value(sent ? null : hlc),
            ),
          );
      return;
    }
    final current = sent ? existing.lastHlcSent : existing.lastHlcReceived;
    if (current != null && current.compareTo(hlc) >= 0) return; // never regress
    await (_db.update(_db.syncPeers)
          ..where((t) => t.deviceId.equals(deviceId)))
        .write(
      sent
          ? SyncPeersCompanion(lastHlcSent: Value(hlc))
          : SyncPeersCompanion(lastHlcReceived: Value(hlc)),
    );
  }
}
