import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/ai/data/ai_usage_recorder.dart';
import 'package:monatiza/modules/ai/data/recording_ai.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';
import 'package:monatiza/modules/ai/domain/ai_receipt_reader.dart';

class _FakeCategorizer implements AiCategorizer {
  _FakeCategorizer(this._usage);
  final AiUsage _usage;
  int calls = 0;

  @override
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request) async {
    calls++;
    return AiCategorizationResult(suggestions: const [], usage: _usage);
  }
}

class _ThrowingCategorizer implements AiCategorizer {
  @override
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request) async {
    throw StateError('rejected');
  }
}

class _FakeReader implements AiReceiptReader {
  _FakeReader(this._usage);
  final AiUsage _usage;

  @override
  Future<AiReceiptExtraction> readFromImage(AiReceiptImage image) async {
    return AiReceiptExtraction(
      items: const [],
      totalCents: 0,
      issuedAt: '2026-12-21T10:00:00-03:00',
      usage: _usage,
    );
  }
}

void main() {
  late appdb.AppDatabase db;
  late AiUsageRecorder recorder;

  setUp(() {
    db = appdb.AppDatabase(NativeDatabase.memory());
    final clock = HlcClock(Hlc.initial('dev'));
    recorder = AiUsageRecorder(database: db, clock: clock, deviceId: 'dev');
  });
  tearDown(() => db.close());

  Future<List<appdb.AiUsage>> usageRows() => db.select(db.aiUsages).get();

  test('categorizer records one usage row and fires onRecorded', () async {
    var refreshed = 0;
    final decorated = RecordingAiCategorizer(
      _FakeCategorizer(const AiUsage(inputTokens: 12, outputTokens: 3)),
      recorder,
      onRecorded: () => refreshed++,
    );

    final result = await decorated.categorize(
      const AiCategorizationRequest(products: [], leafCategories: []),
    );

    expect(result.usage.inputTokens, 12);
    final rows = await usageRows();
    expect(rows.length, 1);
    expect(rows.single.inputTokens, 12);
    expect(rows.single.outputTokens, 3);
    expect(rows.single.deviceId, 'dev');
    expect(refreshed, 1);
  });

  test('photo reader records one usage row', () async {
    final decorated = RecordingAiReceiptReader(
      _FakeReader(const AiUsage(inputTokens: 40, outputTokens: 7)),
      recorder,
    );

    await decorated.readFromImage(
      AiReceiptImage(bytes: Uint8List(0), leafCategories: const []),
    );

    final rows = await usageRows();
    expect(rows.length, 1);
    expect(rows.single.inputTokens, 40);
    expect(rows.single.outputTokens, 7);
  });

  test('a failed call records nothing (a rejected request keeps the quota)',
      () async {
    final decorated = RecordingAiCategorizer(_ThrowingCategorizer(), recorder);

    await expectLater(
      decorated.categorize(
        const AiCategorizationRequest(products: [], leafCategories: []),
      ),
      throwsStateError,
    );

    expect(await usageRows(), isEmpty);
  });
}
