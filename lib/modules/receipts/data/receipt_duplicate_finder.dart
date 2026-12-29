import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' as data;
import 'package:monatiza/modules/receipts/domain/duplicate_finder.dart';

/// Looks up a possible duplicate of a receipt among the stored ones (T-28).
///
/// Queries non-deleted receipts with the **same total** (the only exact filter;
/// the time window is applied in Dart so a 15-minute match works across
/// midnight — it does NOT filter by day) and delegates the decision to the pure
/// [DuplicateFinder]. Both tickets and manual expenses live in `receipt`
/// (`source = MANUAL`), so one query covers both directions.
class ReceiptDuplicateFinder {
  const ReceiptDuplicateFinder(this._db,
      {this._finder = const DuplicateFinder()});

  final data.AppDatabase _db;
  final DuplicateFinder _finder;

  Future<PossibleDuplicate?> check(DuplicateCandidate candidate) async {
    final rows = await _db.customSelect(
      'SELECT r.id AS id, r.source AS source, r.cnpj AS cnpj, '
      'r.merchant AS merchant, r.total_cents AS total_cents, '
      'r.issued_at AS issued_at, r.access_key AS access_key, '
      '(SELECT i.description FROM receipt_item i WHERE i.receipt_id = r.id '
      'ORDER BY i.line_number LIMIT 1) AS first_desc '
      'FROM receipt r WHERE r.deleted = 0 AND r.total_cents = ?',
      variables: [Variable<int>(candidate.totalCents)],
      readsFrom: {_db.receipts, _db.receiptItems},
    ).get();

    final existing = rows.map((row) {
      final manual = row.read<String>('source') == 'MANUAL';
      return DuplicateCandidate(
        id: row.read<String>('id'),
        cnpj: row.read<String?>('cnpj'),
        name: manual ? row.read<String?>('first_desc') : row.read<String?>('merchant'),
        totalCents: row.read<int>('total_cents'),
        issuedAt: row.read<String>('issued_at'),
        isManual: manual,
        hasKey: row.read<String?>('access_key') != null,
      );
    }).toList();

    return _finder.find(candidate, existing);
  }
}
