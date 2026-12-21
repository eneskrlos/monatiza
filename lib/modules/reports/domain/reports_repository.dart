import 'package:monatiza/modules/reports/domain/report_models.dart';

/// Reactive read model for the charts (RF-09). All sums are computed with SQL
/// in SQLite; the streams re-emit when the underlying tables change.
///
/// Scope: the whole household — every receipt is counted, regardless of which
/// user recorded it (decision D-62, P-03). Deleted receipts and deleted items
/// are excluded.
abstract interface class ReportsRepository {
  /// Spending per leaf category over [range], highest first (view 1).
  Stream<List<CategoryTotal>> categoryTotals(DateRange range);

  /// Spending per category per month, for the calendar months from
  /// [startMonth] to [endMonth] inclusive (`YYYY-MM`), oldest first (view 2).
  Stream<List<MonthlyCategoryTotal>> monthlyTotals({
    required String startMonth,
    required String endMonth,
  });

  /// Spending per product (by description) within [categoryId] over [range],
  /// highest first (view 3).
  Stream<List<ProductTotal>> productTotals({
    required String categoryId,
    required DateRange range,
  });
}
