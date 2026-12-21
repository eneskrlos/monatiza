import 'package:monatiza/modules/categories/domain/user_role.dart';

/// A keyword → category rule as shown in management (T-17, RF-05.6). The
/// category name is resolved for display.
typedef CategoryRuleView = ({
  String id,
  String keyword,
  String categoryId,
  String categoryName,
});

/// Create/list/delete of the keyword rules used by the no-AI categorization
/// (`category_rule`). T-11 only reads them (in `receipts`); managing them is
/// T-17 (D-60). Writes require an ADMIN actor (RF-07.1) and throw
/// [AdminRequiredException] otherwise.
abstract interface class CategoryRuleRepository {
  /// All active (not deleted) rules, longest keyword first.
  Future<List<CategoryRuleView>> rules();

  /// Creates a rule mapping [keyword] to the category [categoryId].
  Future<void> create({
    required UserRole actorRole,
    required String keyword,
    required String categoryId,
  });

  /// Logically deletes the rule [id] (travels as `deleted = 1` when syncing).
  Future<void> delete({
    required UserRole actorRole,
    required String id,
  });
}
