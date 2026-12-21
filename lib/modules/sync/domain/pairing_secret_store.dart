import 'dart:typed_data';

/// Persists the shared pairing secret (RF-10.1). Backed by
/// `flutter_secure_storage` in `data/`. The secret is never shown as text nor
/// written to logs (D-21).
abstract interface class PairingSecretStore {
  /// Stores (or replaces) the shared secret.
  Future<void> save(Uint8List secret);

  /// Returns the stored secret, or null if the phone is not paired yet.
  Future<Uint8List?> read();

  /// Whether a secret is already stored.
  Future<bool> hasSecret();

  /// Removes the stored secret (unpair).
  Future<void> clear();
}
