import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/modules/ai/data/ai_gate.dart';
import 'package:monatiza/modules/ai/data/ai_usage_counter.dart';
import 'package:monatiza/modules/ai/domain/ai_manual_switch.dart';
import 'package:monatiza/modules/ai/domain/ai_quota.dart';

class _FakeSwitch implements AiManualSwitch {
  _FakeSwitch(this._forced);
  bool _forced;
  @override
  Future<bool> isNoAiForced() async => _forced;
  @override
  Future<void> setNoAiForced(bool value) async => _forced = value;
}

void main() {
  late appdb.AppDatabase db;
  setUp(() => db = appdb.AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  final at = DateTime.utc(2026, 12, 20, 20); // Pacific day 2026-12-20.

  Future<void> seedUsages(int count) async {
    for (var i = 0; i < count; i++) {
      await db.into(db.aiUsages).insert(
            appdb.AiUsagesCompanion.insert(
              id: 'u$i',
              updatedAt: '1',
              updatedBy: 'dev',
              date: '2026-12-20',
              deviceId: 'dev',
              inputTokens: 1,
              outputTokens: 1,
            ),
          );
    }
  }

  AiGate gate({
    bool forced = false,
    bool network = true,
    int limit = 500,
  }) =>
      AiGate(
        counter: AiUsageCounter(db),
        manualSwitch: _FakeSwitch(forced),
        hasNetwork: () async => network,
        limit: limit,
      );

  test('enabled when under quota, switch off and online', () async {
    await seedUsages(3);
    final a = await gate().evaluate(at: at);
    expect(a.mode, AiMode.enabled);
    expect(a.isEnabled, isTrue);
    expect(a.quota.used, 3);
  });

  test('manual switch wins over everything else', () async {
    await seedUsages(1);
    final a = await gate(forced: true, network: false).evaluate(at: at);
    expect(a.mode, AiMode.manualOff);
    expect(a.isEnabled, isFalse);
  });

  test('quota exhausted beats the network check', () async {
    await seedUsages(5);
    final a = await gate(network: false, limit: 5).evaluate(at: at);
    expect(a.mode, AiMode.quotaExhausted);
    expect(a.quota.exhausted, isTrue);
  });

  test('offline when under quota, switch off but no network', () async {
    await seedUsages(1);
    final a = await gate(network: false).evaluate(at: at);
    expect(a.mode, AiMode.offline);
  });

  test('order: manual off checked before quota', () async {
    await seedUsages(5);
    final a = await gate(forced: true, limit: 5).evaluate(at: at);
    expect(a.mode, AiMode.manualOff);
  });
}
