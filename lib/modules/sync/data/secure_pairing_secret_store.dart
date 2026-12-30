import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:monatiza/core/security/secure_storage.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';

/// [PairingSecretStore] backed by `flutter_secure_storage` (RF-10.1, D-21).
/// The secret is kept base64-encoded under a single key; the two phones of the
/// household share one secret.
class SecurePairingSecretStore implements PairingSecretStore {
  SecurePairingSecretStore({FlutterSecureStorage? storage})
      : _storage = storage ?? appSecureStorage;

  /// Secure-storage entry name for the shared pairing secret.
  static const String keyName = 'sync_pairing_secret';

  final FlutterSecureStorage _storage;

  @override
  Future<void> save(Uint8List secret) =>
      _storage.write(key: keyName, value: base64.encode(secret));

  @override
  Future<Uint8List?> read() async {
    final value = await _storage.read(key: keyName);
    if (value == null || value.isEmpty) return null;
    return base64.decode(value);
  }

  @override
  Future<bool> hasSecret() async {
    final value = await _storage.read(key: keyName);
    return value != null && value.isNotEmpty;
  }

  @override
  Future<void> clear() => _storage.delete(key: keyName);
}
