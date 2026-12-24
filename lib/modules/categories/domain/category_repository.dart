import 'package:monatiza/modules/categories/domain/category.dart';
import 'package:monatiza/modules/categories/domain/user_role.dart';

/// Access to the categories (RF-07). The interface lives in `domain/` and the
/// drift implementation in `data/` (D-25), so the storage can change later
/// without touching callers. Write operations require an ADMIN actor (RF-07.1)
/// and throw [AdminRequiredException] otherwise.
abstract interface class CategoryRepository {
  /// Inserts the initial categories (doc/plan.md section 7) if they are not
  /// present yet. Idempotent: safe to call on every startup.
  Future<void> seedInitialCategories();

  /// All active, non-deleted categories, parents before their subcategories.
  Future<List<Category>> activeCategories();

  /// Reactive version of [activeCategories]: emits again whenever the stored
  /// categories change (T-23), so the management list and the review dropdown
  /// refresh on their own without a button.
  Stream<List<Category>> watchActiveCategories();

  /// Active leaf categories (those without active subcategories), excluding the
  /// reserved `Sem categoria`. This is the list sent to the AI (RF-03.4 /
  /// RF-04.4); the parent is deduced in the app.
  Future<List<Category>> activeLeafCategories();

  /// Reactive version of [activeLeafCategories] (T-23): emits again on every
  /// change so the review dropdown reflects new/renamed/deactivated categories.
  Stream<List<Category>> watchActiveLeafCategories();

  /// Creates a category (or subcategory when [parentId] is given) and returns
  /// it.
  Future<Category> create({
    required UserRole actorRole,
    required String name,
    String? parentId,
  });

  /// Renames the category [id].
  Future<void> rename({
    required UserRole actorRole,
    required String id,
    required String name,
  });

  /// Deactivates the category [id] (keeps it, hidden).
  Future<void> deactivate({
    required UserRole actorRole,
    required String id,
  });

  /// Deletes the category [id]. Refuses (throws) when it has receipts or active
  /// subcategories, or when it is the reserved category (RF-07.2).
  Future<void> delete({
    required UserRole actorRole,
    required String id,
  });

  /// Merges [sourceId] into [destinationId]: moves its receipt items, catalog
  /// entries and rules to the destination, reparents its subcategories, and
  /// deactivates the source (RF-07.3). Runs in a single transaction.
  Future<void> merge({
    required UserRole actorRole,
    required String sourceId,
    required String destinationId,
  });
}
