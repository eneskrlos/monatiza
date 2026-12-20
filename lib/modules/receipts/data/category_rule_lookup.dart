import 'package:monatiza/core/database/app_database.dart' show AppDatabase;

/// A keyword → category rule (`category_rule`, RF-05.6).
typedef CategoryRule = ({String keyword, String categoryId});

/// Reads `category_rule` to propose a category by keyword in the no-AI mode
/// (RF-05.6). T-11 only reads the rules; creating/managing them is T-17 (D-60).
class CategoryRuleLookup {
  const CategoryRuleLookup(this._db);

  final AppDatabase _db;

  /// All active (not deleted) rules, longest keyword first so the most specific
  /// match wins.
  Future<List<CategoryRule>> rules() async {
    final rows = await (_db.select(_db.categoryRules)
          ..where((t) => t.deleted.equals(false)))
        .get();
    final list = [
      for (final r in rows) (keyword: r.keyword, categoryId: r.categoryId),
    ]..sort((a, b) => b.keyword.length.compareTo(a.keyword.length));
    return list;
  }

  /// Returns the category id of the first [rules] whose keyword appears in
  /// [description] (case-insensitive), or null.
  static String? match(List<CategoryRule> rules, String description) {
    final haystack = description.toLowerCase();
    for (final rule in rules) {
      final needle = rule.keyword.trim().toLowerCase();
      if (needle.isNotEmpty && haystack.contains(needle)) {
        return rule.categoryId;
      }
    }
    return null;
  }
}
