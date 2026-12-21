import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';

/// The ONLY file that touches the `cryptography` package (D-64). It wraps
/// HKDF-SHA256 (session-key derivation) and AES-GCM (authenticated encryption)
/// so that swapping the crypto package later — e.g. to `cryptography_plus` —
/// changes this file alone.
///
/// A "sealed" message is the base64 of AES-GCM's `nonce || ciphertext || mac`;
/// the GCM tag authenticates it, so a peer without the right key cannot forge
/// or read it (RF-10.3).
class SyncCrypto {
  SyncCrypto() : _aes = AesGcm.with256bits();

  final AesGcm _aes;

  /// Derives a key from [secret] with HKDF-SHA256. [salt] and [info] bind the
  /// key to this session/purpose.
  Future<Uint8List> deriveKey({
    required List<int> secret,
    required List<int> salt,
    required List<int> info,
    int length = 32,
  }) async {
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: length);
    final key = await hkdf.deriveKey(
      secretKey: SecretKey(secret),
      nonce: salt,
      info: info,
    );
    return Uint8List.fromList(await key.extractBytes());
  }

  /// Encrypts [plaintext] under [key] (fresh random nonce each call). [aad] is
  /// authenticated but not encrypted. Returns the base64 wire form.
  Future<String> seal({
    required List<int> key,
    required List<int> plaintext,
    List<int> aad = const [],
  }) async {
    final box = await _aes.encrypt(
      plaintext,
      secretKey: SecretKey(key),
      aad: aad,
    );
    return base64.encode(box.concatenation());
  }

  /// Decrypts a [sealed] wire message under [key]. Throws [SyncAuthException]
  /// if authentication fails (wrong key or tampered message) — this is how a
  /// non-paired peer is rejected.
  Future<Uint8List> open({
    required List<int> key,
    required String sealed,
    List<int> aad = const [],
  }) async {
    final SecretBox box;
    try {
      box = SecretBox.fromConcatenation(
        base64.decode(sealed),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      );
    } on Object {
      throw const SyncAuthException();
    }
    try {
      final clear = await _aes.decrypt(box, secretKey: SecretKey(key), aad: aad);
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const SyncAuthException();
    }
  }
}
