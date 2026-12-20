import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/modules/ai/data/ai_usage_counter.dart';

void main() {
  late appdb.AppDatabase db;
  setUp(() => db = appdb.AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> seed(String id, String date, {bool deleted = false}) =>
      db.into(db.aiUsages).insert(
            appdb.AiUsagesCompanion.insert(
              id: id,
              updatedAt: '1',
              updatedBy: 'dev',
              date: date,
              deviceId: 'dev',
              inputTokens: 1,
              outputTokens: 1,
              deleted: Value(deleted),
            ),
          );

  // Noon UTC-8 on 2026-12-20: unambiguously the Pacific day 2026-12-20.
  final noon = DateTime.utc(2026, 12, 20, 20);

  test('counts only the Pacific day of the given instant', () async {
    await seed('a', '2026-12-20');
    await seed('b', '2026-12-20');
    await seed('c', '2026-12-19');

    expect(await AiUsageCounter(db).usedToday(at: noon), 2);
  });

  test('ignores logically deleted rows', () async {
    await seed('a', '2026-12-20');
    await seed('b', '2026-12-20', deleted: true);

    expect(await AiUsageCounter(db).usedToday(at: noon), 1);
  });

  test('quotaToday builds a snapshot against the limit', () async {
    await seed('a', '2026-12-20');

    final quota = await AiUsageCounter(db).quotaToday(at: noon, limit: 500);
    expect(quota.used, 1);
    expect(quota.limit, 500);
    expect(quota.remaining, 499);
    expect(quota.exhausted, isFalse);
  });

  test('empty day has zero usage', () async {
    expect(await AiUsageCounter(db).usedToday(at: noon), 0);
  });
}
