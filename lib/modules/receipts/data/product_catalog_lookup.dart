import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' show AppDatabase;

/// Looks up previously chosen categories in `product_catalog` (RF-02.5), to
/// pre-fill the review screen for products already categorized before (step
/// (a) of the proposal order, decision T-10 #1).
class ProductCatalogLookup {
  const ProductCatalogLookup(this._db);

  final AppDatabase _db;

  /// Returns a map of `code -> category_id` for the [codes] of merchant [cnpj]
  /// that are present in `product_catalog` (not deleted). Empty when [cnpj] is
  /// null/empty or nothing matches.
  Future<Map<String, String>> categoriesFor(
    String? cnpj,
    Iterable<String> codes,
  ) async {
    final wanted = {
      for (final c in codes)
        if (c.trim().isNotEmpty) c.trim(),
    };
    if (cnpj == null || cnpj.trim().isEmpty || wanted.isEmpty) {
      return const {};
    }

    final rows = await (_db.select(_db.productCatalogs)
          ..where((t) =>
              t.cnpj.equals(cnpj.trim()) &
              t.code.isIn(wanted) &
              t.deleted.equals(false)))
        .get();

    return {for (final row in rows) row.code: row.categoryId};
  }
}
