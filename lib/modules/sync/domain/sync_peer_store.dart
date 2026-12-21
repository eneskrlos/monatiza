/// A known peer: its device id and the (editable, local) display name.
typedef SyncPeerInfo = ({String deviceId, String name});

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

  /// The known peers with their (local, editable) display names (T-17).
  Future<List<SyncPeerInfo>> peers();

  /// Sets the local display name of the peer [deviceId] (T-17, D-63/D-64). The
  /// name is device-local and not synced.
  Future<void> rename(String deviceId, String name);

  /// The greatest `updated_at` (HLC) this phone has already delivered to [deviceId].
  /// Rows newer than this are what we push next (RF-10.4). Null before the first
  /// successful exchange.
  Future<String?> lastHlcSent(String deviceId);

  /// The greatest `updated_at` (HLC) this phone has received from [deviceId]. Used
  /// as the pull watermark when asking the peer for its newer rows (RF-10.4).
  Future<String?> lastHlcReceived(String deviceId);

  /// Moves `last_hlc_sent` for [deviceId] forward to [hlc] (never backwards).
  /// Creates the peer row if it does not exist yet.
  Future<void> advanceSent(String deviceId, String hlc);

  /// Moves `last_hlc_received` for [deviceId] forward to [hlc] (never backwards).
  /// Creates the peer row if it does not exist yet.
  Future<void> advanceReceived(String deviceId, String hlc);
}
