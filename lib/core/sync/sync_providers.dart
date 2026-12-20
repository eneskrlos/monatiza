import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';

/// Secure store for the per-device identifier. DI via Riverpod (D-23).
final deviceIdentityProvider = Provider<DeviceIdentity>((ref) {
  return DeviceIdentity();
});

/// The stable device id (`updated_by` / HLC `nodeId`), created on first use.
final deviceIdProvider = FutureProvider<String>((ref) {
  return ref.watch(deviceIdentityProvider).getOrCreate();
});

/// The live HLC for this device, seeded from the database so it never goes
/// backwards across restarts.
final hlcClockProvider = FutureProvider<HlcClock>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final deviceId = await ref.watch(deviceIdProvider.future);
  return createHlcClock(db, deviceId);
});
