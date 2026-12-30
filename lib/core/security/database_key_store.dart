import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:monatiza/core/security/secure_storage.dart';

/// Stores and retrieves the database encryption key in the platform's secure
/// storage. The key is a 32-byte random value encoded as hex (64 chars).
///
/// This store only reads or creates the key; it never decides *whether* to
/// create one. That decision belongs to [resolveDatabaseKey], which creates a
/// key only on a fresh install (no database yet) and never overwrites an
/// existing one. The key never appears in the code, logs or the repository.
class DatabaseKeyStore {
  DatabaseKeyStore({FlutterSecureStorage? storage, Random? random})
      : _storage = storage ?? appSecureStorage,
        _random = random ?? Random.secure();

  /// Secure-storage entry name for the database key.
  static const String keyName = 'db_encryption_key';

  /// Number of random bytes in the key.
  static const int keyLengthBytes = 32;

  final FlutterSecureStorage _storage;
  final Random _random;

  /// Returns the stored key, or `null` if none is stored.
  ///
  /// A read/decrypt error is **not** swallowed: it propagates so the caller can
  /// refuse to open or recreate anything. (With `resetOnError: false`, see
  /// [appSecureStorage], such an error throws instead of wiping the entry.)
  Future<String?> readKey() async {
    final existing = await _storage.read(key: keyName);
    if (existing == null || existing.isEmpty) return null;
    return existing;
  }

  /// Generates, persists and returns a fresh key.
  ///
  /// Only call this on a fresh install (no database file yet); never when a
  /// database already exists, or its encrypted data would become unreadable.
  Future<String> createKey() async {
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
