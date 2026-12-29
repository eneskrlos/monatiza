import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:monatiza/modules/sync/data/sync_crypto.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

/// Mutual-authentication handshake over the shared pairing secret (RF-10.3).
///
/// Two messages, one HTTP round trip:
///  1. client → server `{v, cnonce, device, proof}` — proof = AES-GCM(Kc) of
///     `client:<id>`, Kc = HKDF(secret, salt=cnonce). Proves the client holds
///     the secret.
///  2. server → client `{v, snonce, device, proof}` — proof = AES-GCM(K) of
///     `server:<id>`, K = HKDF(secret, salt=cnonce‖snonce), the session key.
///     Proves the server holds the secret and fixes the session key for both.
///
/// A peer without the secret cannot produce or open these, so it fails and is
/// ignored. The actual data exchange over the session key K is T-15.
class Handshake {
  Handshake({SyncCrypto? crypto, Random? random})
      : _crypto = crypto ?? SyncCrypto(),
        _random = random ?? Random.secure();

  final SyncCrypto _crypto;
  final Random _random;

  // Handshake/protocol version. Bumped to 2 in T-25 because the synced schema
  // changed (receipt_item.line_number, v3). A peer that sends a different
  // version is rejected here, before any data is exchanged, so two phones on
  // different app/schema versions never swap rows (D-75).
  static const int _version = 2;
  static const int _nonceLength = 16;
  static const List<int> _infoClientAuth = [109, 115, 121, 110, 99, 45, 99]; // "msync-c"
  static const List<int> _infoSession = [109, 115, 121, 110, 99, 45, 115]; // "msync-s"

  /// Step 1 (client). Returns the request JSON plus the state the client needs
  /// to finish ([ClientHandshake]).
  Future<ClientHandshake> beginClient({
    required List<int> secret,
    required String clientDeviceId,
  }) async {
    final cnonce = _nonce();
    final kc = await _crypto.deriveKey(
      secret: secret,
      salt: cnonce,
      info: _infoClientAuth,
    );
    final proof = await _crypto.seal(
      key: kc,
      plaintext: utf8.encode('client:$clientDeviceId'),
      aad: cnonce,
    );
    final request = jsonEncode({
      'v': _version,
      'cnonce': base64.encode(cnonce),
      'device': clientDeviceId,
      'proof': proof,
    });
    return ClientHandshake._(cnonce, clientDeviceId, request);
  }

  /// Step 2 (server). Verifies the client's proof, derives the session key and
  /// returns the response JSON plus the established [SecureSession]. When
  /// [sessionToken] is given it is echoed in the response (cleartext) so the
  /// client can bind the stateless data exchange to the server's in-memory
  /// session (T-15); the token is not secret and never carries the session key.
  Future<({String response, SecureSession session})> serverRespond({
    required List<int> secret,
    required String serverDeviceId,
    required String requestJson,
    String? sessionToken,
  }) async {
    final map = _decode(requestJson);
    final cnonce = _readNonce(map, 'cnonce');
    final clientDeviceId = _readDevice(map);
    final clientProof = _readString(map, 'proof');

    final kc = await _crypto.deriveKey(
      secret: secret,
      salt: cnonce,
      info: _infoClientAuth,
    );
    final clearBytes = await _crypto.open(
      key: kc,
      sealed: clientProof,
      aad: cnonce,
    );
    if (utf8.decode(clearBytes, allowMalformed: true) !=
        'client:$clientDeviceId') {
      throw const SyncAuthException();
    }

    final snonce = _nonce();
    final salt = Uint8List.fromList([...cnonce, ...snonce]);
    final key = await _crypto.deriveKey(
      secret: secret,
      salt: salt,
      info: _infoSession,
    );
    final serverProof = await _crypto.seal(
      key: key,
      plaintext: utf8.encode('server:$serverDeviceId'),
      aad: salt,
    );
    final response = jsonEncode({
      'v': _version,
      'snonce': base64.encode(snonce),
      'device': serverDeviceId,
      'proof': serverProof,
      'session': ?sessionToken,
    });
    return (
      response: response,
      session: SecureSession(
        key: key,
        peerDeviceId: clientDeviceId,
        sessionToken: sessionToken,
      ),
    );
  }

  /// Step 3 (client). Verifies the server's proof and returns the established
  /// [SecureSession].
  Future<SecureSession> clientFinish({
    required List<int> secret,
    required ClientHandshake handshake,
    required String responseJson,
  }) async {
    final map = _decode(responseJson);
    final snonce = _readNonce(map, 'snonce');
    final serverDeviceId = _readDevice(map);
    final serverProof = _readString(map, 'proof');

    final salt = Uint8List.fromList([...handshake._clientNonce, ...snonce]);
    final key = await _crypto.deriveKey(
      secret: secret,
      salt: salt,
      info: _infoSession,
    );
    final clearBytes = await _crypto.open(
      key: key,
      sealed: serverProof,
      aad: salt,
    );
    if (utf8.decode(clearBytes, allowMalformed: true) !=
        'server:$serverDeviceId') {
      throw const SyncAuthException();
    }
    final sessionToken = map['session'];
    return SecureSession(
      key: key,
      peerDeviceId: serverDeviceId,
      sessionToken: sessionToken is String ? sessionToken : null,
    );
  }

  Uint8List _nonce() {
    final bytes = Uint8List(_nonceLength);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return bytes;
  }

  Map<String, Object?> _decode(String raw) {
    final Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } on FormatException {
      throw const SyncProtocolException('not valid JSON');
    }
    if (parsed is! Map) throw const SyncProtocolException('not a JSON object');
    final version = parsed['v'];
    if (version != _version) {
      // A peer that declares a version (even a different one) is a Monatiza
      // app on another schema version → tell the user to update both phones.
      // A missing/garbled version stays a plain protocol error.
      if (version is int) throw const SyncOutdatedPeerException();
      throw const SyncProtocolException('unsupported version');
    }
    return parsed.cast<String, Object?>();
  }

  Uint8List _readNonce(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! String) throw SyncProtocolException('missing $key');
    final Uint8List bytes;
    try {
      bytes = base64.decode(value);
    } on FormatException {
      throw SyncProtocolException('$key not base64');
    }
    if (bytes.length != _nonceLength) {
      throw SyncProtocolException('$key wrong length');
    }
    return bytes;
  }

  String _readDevice(Map<String, Object?> map) {
    final value = map['device'];
    if (value is! String || value.isEmpty) {
      throw const SyncProtocolException('missing device');
    }
    return value;
  }

  String _readString(Map<String, Object?> map, String key) {
    final value = map[key];
    if (value is! String || value.isEmpty) {
      throw SyncProtocolException('missing $key');
    }
    return value;
  }
}

/// Client-side handshake state kept between step 1 and step 3.
class ClientHandshake {
  const ClientHandshake._(this._clientNonce, this.clientDeviceId, this.request);

  final Uint8List _clientNonce;
  final String clientDeviceId;

  /// The JSON to POST to the server.
  final String request;
}
