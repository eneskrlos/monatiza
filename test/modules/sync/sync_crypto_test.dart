import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/sync/data/sync_crypto.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';

void main() {
  final crypto = SyncCrypto();
  final secret = Uint8List.fromList(List<int>.generate(32, (i) => i));
  final salt = utf8.encode('salt');
  final info = utf8.encode('info');

  test('deriveKey is deterministic and 32 bytes', () async {
    final k1 = await crypto.deriveKey(secret: secret, salt: salt, info: info);
    final k2 = await crypto.deriveKey(secret: secret, salt: salt, info: info);
    expect(k1.length, 32);
    expect(k1, k2);
  });

  test('different salt yields a different key', () async {
    final k1 = await crypto.deriveKey(secret: secret, salt: salt, info: info);
    final k2 = await crypto.deriveKey(
        secret: secret, salt: utf8.encode('other'), info: info);
    expect(k1, isNot(k2));
  });

  test('seal then open round-trips the plaintext', () async {
    final key = await crypto.deriveKey(secret: secret, salt: salt, info: info);
    final message = utf8.encode('hello sync');

    final sealed = await crypto.seal(key: key, plaintext: message);
    final opened = await crypto.open(key: key, sealed: sealed);

    expect(opened, message);
  });

  test('aad is authenticated: wrong aad fails to open', () async {
    final key = await crypto.deriveKey(secret: secret, salt: salt, info: info);
    final sealed = await crypto.seal(
      key: key,
      plaintext: utf8.encode('x'),
      aad: utf8.encode('aad-1'),
    );
    await expectLater(
      crypto.open(key: key, sealed: sealed, aad: utf8.encode('aad-2')),
      throwsA(isA<SyncAuthException>()),
    );
  });

  test('a wrong key cannot open the message', () async {
    final key = await crypto.deriveKey(secret: secret, salt: salt, info: info);
    final other = await crypto.deriveKey(
      secret: Uint8List.fromList(List<int>.generate(32, (i) => i + 1)),
      salt: salt,
      info: info,
    );
    final sealed = await crypto.seal(key: key, plaintext: utf8.encode('x'));

    await expectLater(
      crypto.open(key: other, sealed: sealed),
      throwsA(isA<SyncAuthException>()),
    );
  });

  test('a tampered message fails to open', () async {
    final key = await crypto.deriveKey(secret: secret, salt: salt, info: info);
    final sealed = await crypto.seal(key: key, plaintext: utf8.encode('x'));
    final tampered = base64.encode(
      base64.decode(sealed)..[0] ^= 0xFF,
    );

    await expectLater(
      crypto.open(key: key, sealed: tampered),
      throwsA(isA<SyncAuthException>()),
    );
  });
}
