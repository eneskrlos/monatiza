import 'dart:convert';
import 'dart:io';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/handshake.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

/// Local HTTP server that answers the pairing handshake (RF-10.3). It binds to
/// an ephemeral port on all interfaces so the peer on the same wifi can reach
/// it; the advertised port (via bonsoir) is [port].
///
/// Only `POST /sync/handshake` is handled in T-14. A caller without the shared
/// secret fails authentication (401) and is thereby ignored. The data-exchange
/// endpoints come in T-15.
class SyncServer {
  SyncServer({
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
    required SyncPeerStore peerStore,
    Handshake? handshake,
  })  : _secrets = secretStore,
        _identity = deviceIdentity,
        _peers = peerStore,
        _handshake = handshake ?? Handshake();

  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;
  final SyncPeerStore _peers;
  final Handshake _handshake;

  HttpServer? _server;

  /// The port the server is listening on, or null when stopped.
  int? get port => _server?.port;

  /// Binds the server and starts handling requests. Returns the bound port.
  Future<int> start() async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    server.listen(_handle);
    return server.port;
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handle(HttpRequest request) async {
    if (request.method != 'POST' ||
        request.uri.path != '/sync/handshake') {
      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
      return;
    }

    try {
      final secret = await _secrets.read();
      if (secret == null) {
        await _respond(request, HttpStatus.forbidden, '{"error":"not paired"}');
        return;
      }
      final body = await utf8.decoder.bind(request).join();
      final deviceId = await _identity.getOrCreate();
      final result = await _handshake.serverRespond(
        secret: secret,
        serverDeviceId: deviceId,
        requestJson: body,
      );
      await _peers.recordPeer(result.session.peerDeviceId);
      await _respond(request, HttpStatus.ok, result.response);
    } on SyncAuthException {
      await _respond(
          request, HttpStatus.unauthorized, '{"error":"auth"}');
    } on SyncProtocolException {
      await _respond(
          request, HttpStatus.badRequest, '{"error":"protocol"}');
    } on Object {
      await _respond(
          request, HttpStatus.internalServerError, '{"error":"internal"}');
    }
  }

  Future<void> _respond(HttpRequest request, int status, String body) async {
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.json;
    request.response.write(body);
    await request.response.close();
  }
}
