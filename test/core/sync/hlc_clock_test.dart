import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  group('HlcClock.issue', () {
    test('hands out strictly increasing, parseable timestamps', () {
      final clock = HlcClock(Hlc.initial('dev'));
      final a = Hlc.parse(clock.issue());
      final b = Hlc.parse(clock.issue());
      expect(b.compareTo(a) > 0, isTrue);
    });
  });

  group('createHlcClock', () {
    test('starts from wall time when the database is empty', () async {
      final wall = DateTime.utc(2026, 12, 19, 12);
      final clock = await createHlcClock(db, 'dev', wallTime: wall);
      final issued = Hlc.parse(clock.issue(wallTime: wall));
      expect(issued.physical, wall.millisecondsSinceEpoch);
    });

    test('is never behind a timestamp already stored in the database',
        () async {
      final future = DateTime.utc(2030).millisecondsSinceEpoch;
      final stored = Hlc(physical: future, counter: 5, nodeId: 'other');
      await db.into(db.categories).insert(
            CategoriesCompanion.insert(
              id: 'x',
              name: 'X',
              updatedAt: stored.toText(),
              updatedBy: 'other',
            ),
          );

      final now = DateTime.utc(2026, 12, 19);
      final clock = await createHlcClock(db, 'dev', wallTime: now);
      final issued = Hlc.parse(clock.issue(wallTime: now));

      expect(issued.compareTo(stored) > 0, isTrue,
          reason: 'the clock must stay ahead of the stored value');
    });
  });
}
