import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' show AppDatabase;
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/ai/data/ai_usage_recorder.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';

void main() {
  late AppDatabase db;
  late AiUsageRecorder recorder;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    recorder = AiUsageRecorder(
      database: db,
      clock: HlcClock(Hlc.initial('dev')),
      deviceId: 'dev',
    );
  });
  tearDown(() => db.close());

  test('records a usage row with date, device and token counts', () async {
    await recorder.record(
      const AiUsage(inputTokens: 10, outputTokens: 20),
      at: DateTime(2026, 12, 20),
    );

    final rows = await db.select(db.aiUsages).get();
    expect(rows.length, 1);
    final row = rows.single;
    expect(row.date, '2026-12-20');
    expect(row.deviceId, 'dev');
    expect(row.updatedBy, 'dev');
    expect(row.inputTokens, 10);
    expect(row.outputTokens, 20);
  });
}
