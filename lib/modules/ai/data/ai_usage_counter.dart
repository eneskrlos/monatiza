import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' show AppDatabase;
import 'package:monatiza/core/time/pacific_day.dart';
import 'package:monatiza/modules/ai/domain/ai_quota.dart';

/// Counts today's AI requests from `ai_usage` (RF-05.1). Each row is one
/// request. The day is the Pacific day (D-59/D-60), matching the quota reset.
///
/// Note: without sync (T-13+), this only sees requests made on **this** phone;
/// the quota is per project, so the real safety net against exceeding it is the
/// 429 handling (D-60).
class AiUsageCounter {
  const AiUsageCounter(this._db);

  final AppDatabase _db;

  /// Number of requests recorded for the Pacific day of [at] (now by default).
  Future<int> usedToday({DateTime? at}) async {
    final day = pacificDay(at ?? DateTime.now());
    final rows = await (_db.select(_db.aiUsages)
          ..where((t) => t.date.equals(day) & t.deleted.equals(false)))
        .get();
    return rows.length;
  }

  /// Today's quota snapshot.
  Future<AiQuota> quotaToday({DateTime? at, int limit = kAiFreeTierDailyRequests}) async {
    return AiQuota(used: await usedToday(at: at), limit: limit);
  }
}
