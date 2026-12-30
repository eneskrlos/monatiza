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

  group('DatabaseKeyStore.readKey', () {
    test('returns null when nothing is stored', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = DatabaseKeyStore();
      expect(await store.readKey(), isNull);
    });

    test('returns the stored key', () async {
      final stored = 'ab' * 32; // 64 hex chars
      FlutterSecureStorage.setMockInitialValues(
        {DatabaseKeyStore.keyName: stored},
      );
      final store = DatabaseKeyStore();
      expect(await store.readKey(), stored);
    });
  });

  group('DatabaseKeyStore.createKey', () {
    test('generates, persists and returns a fresh key', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final store = DatabaseKeyStore(random: Random(7));

      final created = await store.createKey();
      expect(created, matches(hex64));
      // Persisted, so a later read returns the same key.
      expect(await store.readKey(), created);
    });
  });
}
