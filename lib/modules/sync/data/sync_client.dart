import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/handshake.dart';
import 'package:monatiza/modules/sync/data/sync_crypto.dart';
import 'package:monatiza/modules/sync/data/sync_exchange.dart';
import 'package:monatiza/modules/sync/data/sync_payload.dart';
import 'package:monatiza/modules/sync/domain/lost_category_warning.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

/// Connects to a discovered peer, runs the handshake (RF-10.3) and then the
/// incremental row exchange (RF-10.4). On a successful handshake the peer is
/// recorded in `sync_peer` (D-63).
class SyncClient {
  SyncClient({
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
    required SyncPeerStore peerStore,
    Handshake? handshake,
    SyncCrypto? crypto,
    SyncExchange? exchange,
    Duration timeout = const Duration(seconds: 5),
  })  : _secrets = secretStore,
        _identity = deviceIdentity,
        _peerBook = peerStore,
        _handshake = handshake ?? Handshake(),
        _crypto = crypto ?? SyncCrypto(),
        _exchanger = exchange,
        _requestTimeout = timeout;

  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;
  final SyncPeerStore _peerBook;
  final Handshake _handshake;
  final SyncCrypto _crypto;
  final SyncExchange? _exchanger;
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

    final String responseJson;
    try {
      responseJson = await _post(peer, '/sync/handshake', hs.request);
    } on SyncProtocolException {
      // A shipped v2 peer rejects our (v3) handshake with 400 — it does not
      // know the 426 signal. A well-formed handshake refused at the protocol
      // level means the peer speaks a different version, so tell the user to
      // update both phones (T-25, D-75). (A 426 peer throws the outdated
      // exception directly and is not caught here.)
      throw const SyncOutdatedPeerException();
    }

    final session = await _handshake.clientFinish(
      secret: secret,
      handshake: hs,
      responseJson: responseJson,
    );
    await _peerBook.recordPeer(session.peerDeviceId);
    return session;
  }

  /// Runs one incremental exchange over an established [session] (RF-10.4): push
  /// our newer rows, pull the peer's newer rows, merge them in a transaction and
  /// advance the watermarks. Returns how many rows moved each way and any
  /// hand-picked categories a receipt merge could not keep (T-28, D7).
  Future<({int pulled, int pushed, List<LostCategoryWarning> lost})> exchange(
    DiscoveredPeer peer,
    SecureSession session,
  ) async {
    final exchange = _exchanger;
    final token = session.sessionToken;
    if (exchange == null || token == null) {
      throw const SyncProtocolException('no session for exchange');
    }
    final peerId = session.peerDeviceId;
    final since = await exchange.lastReceivedFrom(peerId);
    final outgoing = await exchange.pushRows(peerId);

    final requestPlain =
        jsonEncode({'v': 1, 'since': since, 'rows': outgoing.toJson()});
    final sealed = await _crypto.seal(
      key: session.key,
      plaintext: utf8.encode(requestPlain),
      aad: utf8.encode(token),
    );

    final responseSealed =
        await _post(peer, '/sync/exchange', sealed, sessionToken: token);

    final responsePlain = await _crypto.open(
      key: session.key,
      sealed: responseSealed,
      aad: utf8.encode(token),
    );
    final decoded = jsonDecode(utf8.decode(responsePlain));
    if (decoded is! Map || decoded['v'] != 1) {
      throw const SyncProtocolException('bad exchange response');
    }
    final incoming =
        SyncPayload.fromJson((decoded['rows'] as Map).cast<String, Object?>());

    final lost = await exchange.ingest(peerId, incoming);
    await exchange.markSent(peerId, outgoing);
    // Record the successful round-trip for the pairing status (T-26). Pure
    // bookkeeping; it does not touch the sync watermarks.
    await _peerBook.markSynced(peerId, DateTime.now().toIso8601String());

    return (
      pulled: incoming.rowCount,
      pushed: outgoing.rowCount,
      lost: lost,
    );
  }

  Future<String> _post(
    DiscoveredPeer peer,
    String path,
    String body, {
    String? sessionToken,
  }) async {
    final client = HttpClient()..connectionTimeout = _requestTimeout;
    try {
      final request = await client
          .postUrl(Uri(
            scheme: 'http',
            host: peer.host,
            port: peer.port,
            path: path,
          ))
          .timeout(_requestTimeout);
      request.headers.contentType = ContentType.json;
      if (sessionToken != null) {
        request.headers.set('x-sync-session', sessionToken);
      }
      request.write(body);
      final response = await request.close().timeout(_requestTimeout);
      final text = await utf8.decoder.bind(response).join();

      switch (response.statusCode) {
        case HttpStatus.ok:
          return text;
        case HttpStatus.unauthorized:
        case HttpStatus.forbidden:
          throw const SyncAuthException();
        case HttpStatus.upgradeRequired:
          throw const SyncOutdatedPeerException();
        case HttpStatus.badRequest:
          throw const SyncProtocolException('peer rejected the request');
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
