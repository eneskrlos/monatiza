import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' as data;
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/sync/uuid.dart';
import 'package:monatiza/modules/categories/domain/category_exceptions.dart';
import 'package:monatiza/modules/categories/domain/category_rule_repository.dart';
import 'package:monatiza/modules/categories/domain/user_role.dart';

/// Drift-backed [CategoryRuleRepository] (D-25). Every write stamps `updated_at`
/// (from the [HlcClock]) and `updated_by` (the device id) so changes sync.
class CategoryRuleRepositoryDrift implements CategoryRuleRepository {
  CategoryRuleRepositoryDrift({
    required data.AppDatabase database,
    required HlcClock clock,
    required String deviceId,
  })  : _db = database,
        _hlcClock = clock,
        _device = deviceId;

  final data.AppDatabase _db;
  final HlcClock _hlcClock;
  final String _device;

  @override
  Future<List<CategoryRuleView>> rules() async {
    final rows = await _db.customSelect(
      'SELECT r.id AS id, r.keyword AS keyword, r.category_id AS category_id, '
      'c.name AS category_name '
      'FROM category_rule r '
      'LEFT JOIN category c ON c.id = r.category_id '
      'WHERE r.deleted = 0',
      readsFrom: {_db.categoryRules, _db.categories},
    ).get();
    final list = [
      for (final r in rows)
        (
          id: r.read<String>('id'),
          keyword: r.read<String>('keyword'),
          categoryId: r.read<String>('category_id'),
          categoryName: r.data['category_name'] as String? ?? '',
        ),
    ]..sort((a, b) => b.keyword.length.compareTo(a.keyword.length));
    return list;
  }

  @override
  Future<void> create({
    required UserRole actorRole,
    required String keyword,
    required String categoryId,
  }) async {
    _requireAdmin(actorRole);
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) {
      throw const InvalidCategoryOperationException('empty keyword');
    }
    await _db.into(_db.categoryRules).insert(
          data.CategoryRulesCompanion.insert(
            id: generateUuid(),
            keyword: trimmed,
            categoryId: categoryId,
            updatedAt: _hlcClock.issue(),
            updatedBy: _device,
          ),
        );
  }

  @override
  Future<void> delete({
    required UserRole actorRole,
    required String id,
  }) async {
    _requireAdmin(actorRole);
    await (_db.update(_db.categoryRules)..where((t) => t.id.equals(id))).write(
      data.CategoryRulesCompanion(
        deleted: const Value(true),
        updatedAt: Value(_hlcClock.issue()),
        updatedBy: Value(_device),
      ),
    );
  }

  void _requireAdmin(UserRole role) {
    if (role != UserRole.admin) throw const AdminRequiredException();
  }
}
