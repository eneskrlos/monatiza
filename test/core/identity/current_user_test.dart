import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/identity/current_user.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';

void main() {
  late AppDatabase db;
  late CurrentUserService service;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    final clock = HlcClock(Hlc.initial('dev'));
    service = CurrentUserService(database: db, clock: clock, deviceId: 'dev');
  });
  tearDown(() => db.close());

  test('seeds a single ADMIN user for this device', () async {
    final id = await service.getOrCreateUserId();

    final users = await db.select(db.users).get();
    expect(users.length, 1);
    expect(users.single.id, id);
    expect(users.single.role, 'ADMIN');
    expect(users.single.deviceId, 'dev');
  });

  test('reuses the existing user on later calls', () async {
    final first = await service.getOrCreateUserId();
    final second = await service.getOrCreateUserId();

    expect(second, first);
    expect((await db.select(db.users).get()).length, 1);
  });
}
