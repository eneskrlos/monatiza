import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/modules/reports/data/reports_repository_drift.dart';
import 'package:monatiza/modules/reports/domain/report_models.dart';
import 'package:monatiza/modules/reports/domain/reports_repository.dart';

/// The reactive read model for the charts, wired with the database.
final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ReportsRepositoryDrift(ref.watch(appDatabaseProvider));
});

/// Spending per category over a date range (view 1).
final categoryTotalsProvider =
    StreamProvider.family<List<CategoryTotal>, DateRange>((ref, range) {
  return ref.watch(reportsRepositoryProvider).categoryTotals(range);
});

/// Argument for [monthlyTotalsProvider]: the inclusive month range (`YYYY-MM`).
typedef MonthRange = ({String startMonth, String endMonth});

/// Spending per category per month over a month range (view 2).
final monthlyTotalsProvider =
    StreamProvider.family<List<MonthlyCategoryTotal>, MonthRange>((ref, r) {
  return ref
      .watch(reportsRepositoryProvider)
      .monthlyTotals(startMonth: r.startMonth, endMonth: r.endMonth);
});

/// Argument for [productTotalsProvider]: a category and a date range.
typedef ProductTotalsArgs = ({String categoryId, DateRange range});

/// Spending per product within a category over a date range (view 3).
final productTotalsProvider =
    StreamProvider.family<List<ProductTotal>, ProductTotalsArgs>((ref, a) {
  return ref
      .watch(reportsRepositoryProvider)
      .productTotals(categoryId: a.categoryId, range: a.range);
});
