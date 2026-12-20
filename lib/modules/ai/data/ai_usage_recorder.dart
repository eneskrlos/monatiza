import 'package:monatiza/core/database/app_database.dart'
    show AppDatabase, AiUsagesCompanion;
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/sync/uuid.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';

/// Records each AI call in `ai_usage` (RF-05.2, D-26): date, device, input and
/// output tokens. The quota is per project (shared by both phones), so the row
/// is synced. The daily-quota logic itself is T-11.
class AiUsageRecorder {
  AiUsageRecorder({
    required AppDatabase database,
    required HlcClock clock,
    required String deviceId,
  })  : _db = database,
        _hlcClock = clock,
        _device = deviceId;

  final AppDatabase _db;
  final HlcClock _hlcClock;
  final String _device;

  /// Inserts a usage row for [usage]. [at] defaults to now (used in tests).
  Future<void> record(AiUsage usage, {DateTime? at}) async {
    final now = at ?? DateTime.now();
    final date = '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    await _db.into(_db.aiUsages).insert(
          AiUsagesCompanion.insert(
            id: generateUuid(),
            updatedAt: _hlcClock.issue(),
            updatedBy: _device,
            date: date,
            deviceId: _device,
            inputTokens: usage.inputTokens,
            outputTokens: usage.outputTokens,
          ),
        );
  }
}
