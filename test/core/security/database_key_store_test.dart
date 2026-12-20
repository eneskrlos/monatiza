import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/security/database_key_store.dart';

void main() {
  final hex64 = RegExp(r'^[0-9a-f]{64}$');

  group('DatabaseKeyStore.generateKeyHex', () {
    test('produces 32 bytes (64 hex chars)', () {
      final store = DatabaseKeyStore(random: Random(1));
      final key = store.generateKeyHex();
      expect(key, matches(hex64));
    });

    test('is deterministic for a given seed', () {
      final a = DatabaseKeyStore(random: Random(42)).generateKeyHex();
      final b = DatabaseKeyStore(random: Random(42)).generateKeyHex();
      expect(a, b);
    });
  });

  group('DatabaseKeyStore.getOrCreateKey', () {
    test('creates a key on first use and reuses it afterwards', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = DatabaseKeyStore(random: Random(7));

      final first = await store.getOrCreateKey();
      expect(first, matches(hex64));

      final second = await store.getOrCreateKey();
      expect(second, first, reason: 'the stored key must be reused');
    });

    test('returns the already stored key', () async {
      final stored = 'ab' * 32; // 64 hex chars
      FlutterSecureStorage.setMockInitialValues(
        {DatabaseKeyStore.keyName: stored},
      );
      final store = DatabaseKeyStore();

      expect(await store.getOrCreateKey(), stored);
    });
  });
}
