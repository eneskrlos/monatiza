import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/identity/current_user.dart';
import 'package:monatiza/core/sync/sync_providers.dart';

/// The local user service, wired with the database, the live HLC and the device
/// id (D-23/D-44).
final currentUserServiceProvider =
    FutureProvider<CurrentUserService>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final clock = await ref.watch(hlcClockProvider.future);
  final deviceId = await ref.watch(deviceIdProvider.future);
  return CurrentUserService(database: db, clock: clock, deviceId: deviceId);
});

/// The id of this device's user (`receipt.user_id`), seeded on first use.
final currentUserIdProvider = FutureProvider<String>((ref) async {
  final service = await ref.watch(currentUserServiceProvider.future);
  return service.getOrCreateUserId();
});

/// This device's user display name (T-17).
final currentUserNameProvider = FutureProvider<String>((ref) async {
  final service = await ref.watch(currentUserServiceProvider.future);
  return service.currentName();
});
