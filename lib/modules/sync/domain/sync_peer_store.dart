/// A known peer: its device id, the (editable, local) display name, and the
/// ISO 8601 time of the last successful sync (null until the first one, T-26).
typedef SyncPeerInfo = ({String deviceId, String name, String? lastSyncAt});

/// Local bookkeeping of the paired peer(s) in `sync_peer` (RF-10, D-63). This
/// is device-local, not synced, so it carries no HLC columns.
abstract interface class SyncPeerStore {
  /// Records a peer. Called both when a QR is scanned (provisional, pre-auth,
  /// T-26) and when a handshake authenticates it (T-14). If the peer is already
  /// known, its row is left untouched (so a name set in Settings — T-17 — is
  /// never overwritten, and a second scan or the later handshake never
  /// duplicates it); otherwise it is inserted with a provisional name equal to
  /// its device id. Being listed does not authenticate the peer — the handshake
  /// is still mandatory to exchange data.
  Future<void> recordPeer(String deviceId);

  /// The device ids of the known peers.
  Future<List<String>> peerIds();

  /// The known peers with their (local, editable) display names (T-17).
  Future<List<SyncPeerInfo>> peers();

  /// The known peers as a stream that re-emits whenever the table changes, so
  /// the UI stays in step without a manual refresh (T-26, like T-23).
  Stream<List<SyncPeerInfo>> watchPeers();

  /// Marks a successful handshake + exchange with [deviceId] at [isoAt]
  /// (ISO 8601). Creates the peer row if missing. Only bookkeeping for the
  /// pairing status; it does not change the sync watermarks (T-26).
  Future<void> markSynced(String deviceId, String isoAt);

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
