import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/identity/identity_providers.dart';
import 'package:monatiza/core/sync/sync_providers.dart';
import 'package:monatiza/modules/manual_expenses/data/manual_expense_repository_drift.dart';
import 'package:monatiza/modules/manual_expenses/domain/manual_expense_repository.dart';

/// The manual-expense repository, wired with the database, the live HLC, the
/// device id and the local user id (D-23/D-25/D-44).
final manualExpenseRepositoryProvider =
    FutureProvider<ManualExpenseRepository>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final clock = await ref.watch(hlcClockProvider.future);
  final deviceId = await ref.watch(deviceIdProvider.future);
  final userId = await ref.watch(currentUserIdProvider.future);
  return ManualExpenseRepositoryDrift(
    database: db,
    clock: clock,
    deviceId: deviceId,
    userId: userId,
  );
});
