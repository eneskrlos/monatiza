/// Local bookkeeping of the paired peer(s) in `sync_peer` (RF-10, D-63). This
/// is device-local, not synced, so it carries no HLC columns.
abstract interface class SyncPeerStore {
  /// Records a peer discovered and authenticated during a handshake (T-14). If
  /// the peer is already known, its row is left untouched (so a name set in
  /// Settings — T-17 — is never overwritten); otherwise it is inserted with a
  /// provisional name equal to its device id.
  Future<void> recordPeer(String deviceId);

  /// The device ids of the known peers.
  Future<List<String>> peerIds();
}
