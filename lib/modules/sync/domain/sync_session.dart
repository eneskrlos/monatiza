import 'dart:typed_data';

/// A peer found on the LAN (RF-10.2), resolved to an address we can connect to.
class DiscoveredPeer {
  const DiscoveredPeer({
    required this.deviceId,
    required this.host,
    required this.port,
  });

  /// The peer's device id, read from the service's TXT attributes.
  final String deviceId;

  final String host;
  final int port;

  @override
  bool operator ==(Object other) =>
      other is DiscoveredPeer &&
      other.deviceId == deviceId &&
      other.host == host &&
      other.port == port;

  @override
  int get hashCode => Object.hash(deviceId, host, port);
}

/// An authenticated, encrypted session with a peer (RF-10.3). [key] is the
/// AES-GCM session key; [peerDeviceId] is the authenticated id of the other
/// phone. [sessionToken] identifies this session on the server so the stateless
/// HTTP data exchange (T-15) can be bound to it; it is null until the client
/// reads it from the handshake response.
class SecureSession {
  const SecureSession({
    required this.key,
    required this.peerDeviceId,
    this.sessionToken,
  });

  final Uint8List key;
  final String peerDeviceId;
  final String? sessionToken;
}
