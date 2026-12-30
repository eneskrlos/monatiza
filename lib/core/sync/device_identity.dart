import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:monatiza/core/security/secure_storage.dart';
import 'package:monatiza/core/sync/uuid.dart';

/// Stable per-device identifier used as the `updated_by` column and as the
/// `nodeId` of the Hybrid Logical Clock (doc/plan.md section 5, D-30/D-31).
///
/// A random UUID is generated on first use and kept in the platform's secure
/// storage, so it survives restarts and stays constant for the life of the
/// install. Each of the two phones ends up with a different id, which is what
/// gives the HLC a total order between them.
class DeviceIdentity {
  DeviceIdentity({FlutterSecureStorage? storage})
      : _storage = storage ?? appSecureStorage;

  /// Secure-storage entry name for the device id.
  static const String keyName = 'device_id';

  final FlutterSecureStorage _storage;

  /// Returns the device id, creating and persisting one on first use.
  Future<String> getOrCreate() async {
    final existing = await _storage.read(key: keyName);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final id = generateUuid();
    await _storage.write(key: keyName, value: id);
    return id;
  }
}
