import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores and retrieves the database encryption key in the platform's secure
/// storage. The key is a 32-byte random value encoded as hex (64 chars).
///
/// The key is created on first use and reused afterwards. It never appears in
/// the code, logs or the repository.
class DatabaseKeyStore {
  DatabaseKeyStore({FlutterSecureStorage? storage, Random? random})
      : _storage = storage ?? const FlutterSecureStorage(),
        _random = random ?? Random.secure();

  /// Secure-storage entry name for the database key.
  static const String keyName = 'db_encryption_key';

  /// Number of random bytes in the key.
  static const int keyLengthBytes = 32;

  final FlutterSecureStorage _storage;
  final Random _random;

  /// Returns the stored key, creating and persisting one on first use.
  Future<String> getOrCreateKey() async {
    final existing = await _storage.read(key: keyName);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final key = generateKeyHex();
    await _storage.write(key: keyName, value: key);
    return key;
  }

  /// Generates a fresh 32-byte random key as a hex string.
  String generateKeyHex() {
    final bytes = List<int>.generate(keyLengthBytes, (_) => _random.nextInt(256));
    final buffer = StringBuffer();
    for (final b in bytes) {
      buffer.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
