import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/handshake.dart';
import 'package:monatiza/modules/sync/data/sync_crypto.dart';
import 'package:monatiza/modules/sync/data/sync_exchange.dart';
import 'package:monatiza/modules/sync/data/sync_payload.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

/// Local HTTP server for the sync channel (RF-10.3/10.4). It binds on all
/// interfaces so the peer on the same wifi can reach it; the advertised port
/// (via bonsoir) is [port]. It prefers the stable [preferredPort] and only falls
/// back to an ephemeral one when it is taken, so the mDNS record stays valid
/// across runs (T-26, D-76).
///
///  * `POST /sync/handshake` authenticates the peer over the shared secret
///    (T-14) and opens an in-memory session identified by a token returned to
///    the client. A caller without the secret fails (401) and is thereby
///    ignored.
///  * `POST /sync/exchange` carries the incremental row exchange (T-15): the
///    body is AES-GCM-sealed under the session key; the `X-Sync-Session` header
///    names the session. The server merges the client's rows and returns its
///    own newer rows, all sealed.
class SyncServer {
  SyncServer({
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
    required SyncPeerStore peerStore,
    Handshake? handshake,
    SyncCrypto? crypto,
    SyncExchange? exchange,
    Duration sessionTtl = const Duration(seconds: 60),
  })  : _secrets = secretStore,
        _identity = deviceIdentity,
        _peerBook = peerStore,
        _handshake = handshake ?? Handshake(),
        _crypto = crypto ?? SyncCrypto(),
        _exchanger = exchange,
        _ttl = sessionTtl;

  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;
  final SyncPeerStore _peerBook;
  final Handshake _handshake;
  final SyncCrypto _crypto;
  final SyncExchange? _exchanger;
  final Duration _ttl;

  final Map<String, _ServerSession> _sessions = {};
  final Random _random = Random.secure();

  /// Stable port preferred by both phones so a stale mDNS record still points at
  /// a live socket (T-26, D-76). Falls back to an ephemeral port only when busy.
  static const int preferredPort = 61505;

  HttpServer? _server;
  Future<int>? _starting;

  /// The port the server is listening on, or null when stopped.
  int? get port => _server?.port;

  /// Whether the server is bound and listening.
  bool get isRunning => _server != null;

  /// True while an inbound session with [peerId] is open (handshake done, its
  /// exchange not finished yet). Used to break a simultaneous-sync tie: if the
  /// peer is already syncing us as a client, we do not also start as a client
  /// toward it (T-26).
  bool isExchangingWith(String peerId) {
    _sweep();
    return _sessions.values.any((s) => s.peerDeviceId == peerId);
  }

  /// Binds the server and starts handling requests. Returns the bound port.
  ///
  /// Idempotent: while one socket is already bound (or a bind is in flight) it
  /// returns that port instead of opening a second socket, so two quick calls
  /// leave a single listener (T-26).
  Future<int> start() {
    final live = _server;
    if (live != null) return Future<int>.value(live.port);
    return _starting ??= _bind();
  }

  Future<int> _bind() async {
    try {
      HttpServer server;
      try {
        server = await HttpServer.bind(InternetAddress.anyIPv4, preferredPort);
      } on SocketException {
        // Port busy (a stale instance, or another app): fall back to ephemeral.
        server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      }
      _server = server;
      server.listen(_handle);
      return server.port;
    } finally {
      _starting = null;
    }
  }

  Future<void> stop() async {
    _sessions.clear();
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handle(HttpRequest request) async {
    if (request.method == 'POST' && request.uri.path == '/sync/handshake') {
      await _handleHandshake(request);
      return;
    }
    if (request.method == 'POST' && request.uri.path == '/sync/exchange') {
      await _handleExchange(request);
      return;
    }
    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
  }

  Future<void> _handleHandshake(HttpRequest request) async {
    try {
      final secret = await _secrets.read();
      if (secret == null) {
        await _respond(request, HttpStatus.forbidden, '{"error":"not paired"}');
        return;
      }
      final body = await utf8.decoder.bind(request).join();
      final deviceId = await _identity.getOrCreate();
      final token = _newToken();
      final result = await _handshake.serverRespond(
        secret: secret,
        serverDeviceId: deviceId,
        requestJson: body,
        sessionToken: token,
      );
      await _peerBook.recordPeer(result.session.peerDeviceId);
      _sweep();
      _sessions[token] = _ServerSession(
        key: result.session.key,
        peerDeviceId: result.session.peerDeviceId,
        expiresAt: DateTime.now().add(_ttl),
      );
      await _respond(request, HttpStatus.ok, result.response);
    } on SyncAuthException {
      await _respond(request, HttpStatus.unauthorized, '{"error":"auth"}');
    } on SyncOutdatedPeerException {
      // Different app/schema version: tell the client with 426 Upgrade
      // Required so it can show "update both phones" (T-25, D-75). No data
      // is exchanged.
      await _respond(request, HttpStatus.upgradeRequired, '{"error":"version"}');
    } on SyncProtocolException {
      await _respond(request, HttpStatus.badRequest, '{"error":"protocol"}');
    } on Object {
      await _respond(
          request, HttpStatus.internalServerError, '{"error":"internal"}');
    }
  }

  Future<void> _handleExchange(HttpRequest request) async {
    final exchange = _exchanger;
    final token = request.headers.value('x-sync-session');
    final session = token == null ? null : _liveSession(token);
    if (exchange == null || session == null || token == null) {
      await _respond(request, HttpStatus.unauthorized, '{"error":"session"}');
      return;
    }
    try {
      final sealed = await utf8.decoder.bind(request).join();
      final clearBytes = await _crypto.open(
        key: session.key,
        sealed: sealed,
        aad: utf8.encode(token),
      );
      final decoded = jsonDecode(utf8.decode(clearBytes));
      if (decoded is! Map || decoded['v'] != 1) {
        throw const SyncProtocolException('bad exchange request');
      }
      final since = decoded['since'];
      final incoming = SyncPayload.fromJson(
          (decoded['rows'] as Map).cast<String, Object?>());

      await exchange.ingest(session.peerDeviceId, incoming);
      final outgoing = await exchange.pullSince(
          since is String ? since : null, session.peerDeviceId);
      await exchange.markSent(session.peerDeviceId, outgoing);

      final responsePlain = jsonEncode({'v': 1, 'rows': outgoing.toJson()});
      final responseSealed = await _crypto.seal(
        key: session.key,
        plaintext: utf8.encode(responsePlain),
        aad: utf8.encode(token),
      );
      _sessions.remove(token); // single use; a retry re-handshakes
      // Record the successful round-trip for the pairing status (T-26). Pure
      // bookkeeping; it does not touch the sync watermarks.
      await _peerBook.markSynced(
          session.peerDeviceId, DateTime.now().toIso8601String());
      await _respond(request, HttpStatus.ok, responseSealed,
          contentType: ContentType.text);
    } on SyncAuthException {
      await _respond(request, HttpStatus.unauthorized, '{"error":"auth"}');
    } on SyncProtocolException {
      await _respond(request, HttpStatus.badRequest, '{"error":"protocol"}');
    } on Object {
      await _respond(
          request, HttpStatus.internalServerError, '{"error":"internal"}');
    }
  }

  String _newToken() {
    final bytes = Uint8List(16);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return base64Url.encode(bytes);
  }

  _ServerSession? _liveSession(String token) {
    final session = _sessions[token];
    if (session == null) return null;
    if (DateTime.now().isAfter(session.expiresAt)) {
      _sessions.remove(token);
      return null;
    }
    return session;
  }

  void _sweep() {
    final now = DateTime.now();
    _sessions.removeWhere((_, s) => now.isAfter(s.expiresAt));
  }

  Future<void> _respond(
    HttpRequest request,
    int status,
    String body, {
    ContentType? contentType,
  }) async {
    request.response.statusCode = status;
    request.response.headers.contentType = contentType ?? ContentType.json;
    request.response.write(body);
    await request.response.close();
  }
}

class _ServerSession {
  _ServerSession({
    required this.key,
    required this.peerDeviceId,
    required this.expiresAt,
  });

  final Uint8List key;
  final String peerDeviceId;
  final DateTime expiresAt;
}
