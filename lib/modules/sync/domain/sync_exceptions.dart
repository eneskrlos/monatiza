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

/// The handshake message was not understood (wrong shape or version).
class SyncProtocolException extends SyncException {
  const SyncProtocolException(super.message);
}

/// Could not reach the peer (no route, refused, timeout). Includes the
/// guest-network case where the router isolates clients (RF-10.7).
class SyncUnavailableException extends SyncException {
  const SyncUnavailableException([super.message = 'peer unreachable']);
}
