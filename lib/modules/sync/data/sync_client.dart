import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/handshake.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

/// Connects to a discovered peer and runs the handshake, establishing an
/// authenticated [SecureSession] (RF-10.3). On success the peer is recorded in
/// `sync_peer` (D-63). The row exchange over the session is T-15.
class SyncClient {
  SyncClient({
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
    required SyncPeerStore peerStore,
    Handshake? handshake,
    Duration timeout = const Duration(seconds: 5),
  })  : _secrets = secretStore,
        _identity = deviceIdentity,
        _peers = peerStore,
        _handshake = handshake ?? Handshake(),
        _requestTimeout = timeout;

  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;
  final SyncPeerStore _peers;
  final Handshake _handshake;
  final Duration _requestTimeout;

  /// Performs the handshake with [peer]. Throws [SyncAuthException] if the peer
  /// does not share our secret, [SyncUnavailableException] if it cannot be
  /// reached, or [SyncProtocolException] on a malformed reply.
  Future<SecureSession> connect(DiscoveredPeer peer) async {
    final secret = await _secrets.read();
    if (secret == null) {
      throw const SyncAuthException();
    }
    final deviceId = await _identity.getOrCreate();
    final hs = await _handshake.beginClient(
      secret: secret,
      clientDeviceId: deviceId,
    );

    final responseJson = await _post(peer, hs.request);

    final session = await _handshake.clientFinish(
      secret: secret,
      handshake: hs,
      responseJson: responseJson,
    );
    await _peers.recordPeer(session.peerDeviceId);
    return session;
  }

  Future<String> _post(DiscoveredPeer peer, String body) async {
    final client = HttpClient()..connectionTimeout = _requestTimeout;
    try {
      final request = await client
          .postUrl(Uri(
            scheme: 'http',
            host: peer.host,
            port: peer.port,
            path: '/sync/handshake',
          ))
          .timeout(_requestTimeout);
      request.headers.contentType = ContentType.json;
      request.write(body);
      final response = await request.close().timeout(_requestTimeout);
      final text = await utf8.decoder.bind(response).join();

      switch (response.statusCode) {
        case HttpStatus.ok:
          return text;
        case HttpStatus.unauthorized:
        case HttpStatus.forbidden:
          throw const SyncAuthException();
        case HttpStatus.badRequest:
          throw const SyncProtocolException('peer rejected the handshake');
        default:
          throw SyncUnavailableException('status ${response.statusCode}');
      }
    } on SocketException {
      throw const SyncUnavailableException();
    } on HttpException {
      throw const SyncUnavailableException();
    } on TimeoutException {
      throw const SyncUnavailableException('timed out');
    } finally {
      client.close(force: true);
    }
  }
}
