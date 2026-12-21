import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' show AppDatabase;
import 'package:monatiza/modules/categories/categories.dart'
    show reservedCategoryId;
import 'package:monatiza/modules/reports/domain/report_models.dart';
import 'package:monatiza/modules/reports/domain/reports_repository.dart';

/// SQLite/drift implementation of [ReportsRepository].
///
/// The spending date is `receipt.issued_at` (ISO 8601); comparisons use its
/// text prefix (`YYYY-MM-DD` for a range, `YYYY-MM` for a month), which keeps
/// the calendar date exactly as stored. An item with no category is counted as
/// the reserved "Sem categoria".
class ReportsRepositoryDrift implements ReportsRepository {
  const ReportsRepositoryDrift(this._db);

  final AppDatabase _db;

  Set<ResultSetImplementation<Object, Object>> get _sources =>
      {_db.receipts, _db.receiptItems, _db.categories};

  @override
  Stream<List<CategoryTotal>> categoryTotals(DateRange range) {
    return _db.customSelect(
      '''
      SELECT COALESCE(ri.category_id, :reserved) AS category_id,
             c.name AS name,
             SUM(ri.total_price_cents) AS total
      FROM receipt_item ri
      JOIN receipt r ON r.id = ri.receipt_id
      LEFT JOIN category c ON c.id = COALESCE(ri.category_id, :reserved)
      WHERE ri.deleted = 0 AND r.deleted = 0
        AND substr(r.issued_at, 1, 10) >= :start
        AND substr(r.issued_at, 1, 10) <= :end
      GROUP BY COALESCE(ri.category_id, :reserved)
      ORDER BY total DESC, name ASC;
      ''',
      variables: [
        Variable.withString(reservedCategoryId),
        Variable.withString(_date(range.start)),
        Variable.withString(_date(range.end)),
      ],
      readsFrom: _sources,
    ).watch().map(
          (rows) => [
            for (final row in rows)
              CategoryTotal(
                categoryId: row.read<String>('category_id'),
                categoryName: row.read<String?>('name') ?? _reservedName,
                totalCents: row.read<int>('total'),
              ),
          ],
        );
  }

  @override
  Stream<List<MonthlyCategoryTotal>> monthlyTotals({
    required String startMonth,
    required String endMonth,
  }) {
    return _db.customSelect(
      '''
      SELECT substr(r.issued_at, 1, 7) AS month,
             COALESCE(ri.category_id, :reserved) AS category_id,
             c.name AS name,
             SUM(ri.total_price_cents) AS total
      FROM receipt_item ri
      JOIN receipt r ON r.id = ri.receipt_id
      LEFT JOIN category c ON c.id = COALESCE(ri.category_id, :reserved)
      WHERE ri.deleted = 0 AND r.deleted = 0
        AND substr(r.issued_at, 1, 7) >= :startMonth
        AND substr(r.issued_at, 1, 7) <= :endMonth
      GROUP BY month, COALESCE(ri.category_id, :reserved)
      ORDER BY month ASC, total DESC;
      ''',
      variables: [
        Variable.withString(reservedCategoryId),
        Variable.withString(startMonth),
        Variable.withString(endMonth),
      ],
      readsFrom: _sources,
    ).watch().map(
          (rows) => [
            for (final row in rows)
              MonthlyCategoryTotal(
                month: row.read<String>('month'),
                categoryId: row.read<String>('category_id'),
                categoryName: row.read<String?>('name') ?? _reservedName,
                totalCents: row.read<int>('total'),
              ),
          ],
        );
  }

  @override
  Stream<List<ProductTotal>> productTotals({
    required String categoryId,
    required DateRange range,
  }) {
    return _db.customSelect(
      '''
      SELECT ri.description AS description,
             SUM(ri.total_price_cents) AS total,
             COUNT(*) AS cnt
      FROM receipt_item ri
      JOIN receipt r ON r.id = ri.receipt_id
      WHERE ri.deleted = 0 AND r.deleted = 0
        AND COALESCE(ri.category_id, :reserved) = :categoryId
        AND substr(r.issued_at, 1, 10) >= :start
        AND substr(r.issued_at, 1, 10) <= :end
      GROUP BY ri.description
      ORDER BY total DESC, description ASC;
      ''',
      variables: [
        Variable.withString(reservedCategoryId),
        Variable.withString(categoryId),
        Variable.withString(_date(range.start)),
        Variable.withString(_date(range.end)),
      ],
      readsFrom: _sources,
    ).watch().map(
          (rows) => [
            for (final row in rows)
              ProductTotal(
                description: row.read<String>('description'),
                totalCents: row.read<int>('total'),
                lineCount: row.read<int>('cnt'),
              ),
          ],
        );
  }

  /// `YYYY-MM-DD` for comparing against the `issued_at` text prefix.
  static String _date(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  /// Fallback only; the reserved category is seeded in the `category` table.
  static const String _reservedName = 'Sem categoria';
}
