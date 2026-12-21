import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/sync/sync_providers.dart';
import 'package:monatiza/modules/categories/data/category_repository_drift.dart';
import 'package:monatiza/modules/categories/data/category_rule_repository_drift.dart';
import 'package:monatiza/modules/categories/domain/category.dart';
import 'package:monatiza/modules/categories/domain/category_repository.dart';
import 'package:monatiza/modules/categories/domain/category_rule_repository.dart';

/// The categories repository, wired with the database, the live HLC and the
/// device id (D-23/D-25).
final categoryRepositoryProvider =
    FutureProvider<CategoryRepository>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final clock = await ref.watch(hlcClockProvider.future);
  final deviceId = await ref.watch(deviceIdProvider.future);
  return CategoryRepositoryDrift(
    database: db,
    clock: clock,
    deviceId: deviceId,
  );
});

/// The active categories (seeded on first read).
final activeCategoriesProvider = FutureProvider<List<Category>>((ref) async {
  final repo = await ref.watch(categoryRepositoryProvider.future);
  await repo.seedInitialCategories();
  return repo.activeCategories();
});

/// The active leaf categories (excluding the reserved "Sem categoria"), the
/// list sent to the AI (RF-03.4/RF-04.4).
final activeLeafCategoriesProvider = FutureProvider<List<Category>>((ref) async {
  final repo = await ref.watch(categoryRepositoryProvider.future);
  await repo.seedInitialCategories();
  return repo.activeLeafCategories();
});

/// The keyword-rules repository (T-17, D-60), wired like [categoryRepositoryProvider].
final categoryRuleRepositoryProvider =
    FutureProvider<CategoryRuleRepository>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  final clock = await ref.watch(hlcClockProvider.future);
  final deviceId = await ref.watch(deviceIdProvider.future);
  return CategoryRuleRepositoryDrift(
    database: db,
    clock: clock,
    deviceId: deviceId,
  );
});

/// The active keyword rules (T-17).
final categoryRulesProvider =
    FutureProvider<List<CategoryRuleView>>((ref) async {
  final repo = await ref.watch(categoryRuleRepositoryProvider.future);
  return repo.rules();
});
