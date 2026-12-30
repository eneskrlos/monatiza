import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

/// The pairing/sync state shown in Settings (T-26).
enum PairingStatus {
  /// No shared secret yet — the phones are not paired.
  notPaired,

  /// Paired (secret stored) but the other phone has not been seen yet. This is
  /// the phone that generated the QR and is waiting for the other to scan it.
  waitingForPeer,

  /// A peer is registered (this phone scanned the QR) but no sync has completed.
  pairedNotSynced,

  /// At least one handshake + exchange has completed.
  synced,
}

/// Derives the [PairingStatus] from whether a secret is stored and the known
/// peers. Pure and deterministic so it can be unit-tested.
PairingStatus pairingStatusOf({
  required bool isPaired,
  required List<SyncPeerInfo> peers,
}) {
  if (!isPaired) return PairingStatus.notPaired;
  if (peers.isEmpty) return PairingStatus.waitingForPeer;
  final hasSynced = peers.any((p) => p.lastSyncAt != null);
  return hasSynced ? PairingStatus.synced : PairingStatus.pairedNotSynced;
}

/// The most recent `last_sync_at` among [peers], or null if none has synced.
String? lastSyncAtOf(List<SyncPeerInfo> peers) {
  String? latest;
  for (final p in peers) {
    final at = p.lastSyncAt;
    if (at == null) continue;
    if (latest == null || at.compareTo(latest) > 0) latest = at;
  }
  return latest;
}
