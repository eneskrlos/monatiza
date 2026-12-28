/// Base for sync errors (RF-10).
sealed class SyncException implements Exception {
  const SyncException(this.message);
  final String message;
  @override
  String toString() => '$runtimeType: $message';
}

/// Authentication failed: the peer does not hold the shared secret, or a
/// message was tampered with. The peer is ignored (RF-10.2/10.3).
class SyncAuthException extends SyncException {
  const SyncAuthException() : super('authentication failed');
}

/// The handshake message was not understood (wrong shape).
class SyncProtocolException extends SyncException {
  const SyncProtocolException(super.message);
}

/// The paired phone runs a different handshake/schema version, so the two
/// cannot exchange data safely. The handshake is rejected before any data is
/// exchanged; the user is told to update the app on both phones (T-25, D-75).
class SyncOutdatedPeerException extends SyncException {
  const SyncOutdatedPeerException() : super('peer app version mismatch');
}

/// Could not reach the peer (no route, refused, timeout). Includes the
/// guest-network case where the router isolates clients (RF-10.7).
class SyncUnavailableException extends SyncException {
  const SyncUnavailableException([super.message = 'peer unreachable']);
}
