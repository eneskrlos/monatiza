import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/sync/data/secure_pairing_secret_store.dart';

void main() {
  final secret = Uint8List.fromList(List<int>.generate(32, (i) => (i * 7) % 256));

  test('save then read round-trips the secret bytes', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecurePairingSecretStore();

    expect(await store.hasSecret(), isFalse);
    expect(await store.read(), isNull);

    await store.save(secret);

    expect(await store.hasSecret(), isTrue);
    expect(await store.read(), secret);
  });

  test('clear removes the secret', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecurePairingSecretStore();
    await store.save(secret);

    await store.clear();

    expect(await store.hasSecret(), isFalse);
    expect(await store.read(), isNull);
  });
}
