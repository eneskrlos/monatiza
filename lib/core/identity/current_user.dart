import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/sync/uuid.dart';

/// Resolves the local user of this device (D-44).
///
/// There is no login in the MVP: both household members are ADMIN. On first use
/// a single `user` row is seeded for this device (role ADMIN, `device_id` = the
/// device id of D-37) and its id is used as `receipt.user_id`. After syncing,
/// each phone ends up with both users, one per device.
class CurrentUserService {
  CurrentUserService({
    required AppDatabase database,
    required HlcClock clock,
    required String deviceId,
  })  : _db = database,
        _hlcClock = clock,
        _device = deviceId;

  /// Placeholder name until the user sets it (e.g. in settings, T-17).
  static const String defaultName = 'NOMBRE';

  final AppDatabase _db;
  final HlcClock _hlcClock;
  final String _device;

  /// This device's user display name (T-17). Seeds the user on first use.
  Future<String> currentName() async {
    final id = await getOrCreateUserId();
    final row = await (_db.select(_db.users)..where((t) => t.id.equals(id)))
        .getSingle();
    return row.name;
  }

  /// Renames this device's user (T-17). Stamps a new HLC so the change syncs.
  Future<void> updateName(String name) async {
    await getOrCreateUserId();
    await (_db.update(_db.users)
          ..where((t) => t.deviceId.equals(_device) & t.deleted.equals(false)))
        .write(
      UsersCompanion(
        name: Value(name),
        updatedAt: Value(_hlcClock.issue()),
        updatedBy: Value(_device),
      ),
    );
  }

  /// Returns the id of this device's user, seeding it on first use.
  Future<String> getOrCreateUserId() async {
    final existing = await (_db.select(_db.users)
          ..where((t) => t.deviceId.equals(_device) & t.deleted.equals(false)))
        .getSingleOrNull();
    if (existing != null) {
      return existing.id;
    }
    final id = generateUuid();
    await _db.into(_db.users).insert(
          UsersCompanion.insert(
            id: id,
            name: defaultName,
            role: 'ADMIN',
            deviceId: _device,
            updatedAt: _hlcClock.issue(),
            updatedBy: _device,
          ),
        );
    return id;
  }
}
