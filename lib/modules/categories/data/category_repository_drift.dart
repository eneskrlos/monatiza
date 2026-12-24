import 'package:drift/drift.dart';

import 'package:monatiza/core/database/app_database.dart' as data;
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/sync/uuid.dart';
import 'package:monatiza/modules/categories/domain/category.dart';
import 'package:monatiza/modules/categories/domain/category_exceptions.dart';
import 'package:monatiza/modules/categories/domain/category_repository.dart';
import 'package:monatiza/modules/categories/domain/initial_categories.dart';
import 'package:monatiza/modules/categories/domain/user_role.dart';

/// Drift-backed [CategoryRepository] (D-25). Every write stamps `updated_at`
/// (from the [HlcClock]) and `updated_by` (the device id) on each modified row.
class CategoryRepositoryDrift implements CategoryRepository {
  CategoryRepositoryDrift({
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
  Future<void> seedInitialCategories() async {
    await _db.batch((batch) {
      for (final c in initialCategories) {
        batch.insert(
          _db.categories,
          data.CategoriesCompanion.insert(
            id: c.id,
            name: c.name,
            parentId: Value(c.parentId),
            updatedAt: seedHlc,
            updatedBy: seedUpdatedBy,
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }

  /// Builds the `active && !deleted` query, parents before subcategories.
  SimpleSelectStatement<data.$CategoriesTable, data.Category> _activeQuery() =>
      _db.select(_db.categories)
        ..where((t) => t.active.equals(true) & t.deleted.equals(false))
        ..orderBy([
          (t) => OrderingTerm(expression: t.parentId),
          (t) => OrderingTerm(expression: t.name),
        ]);

  /// Keeps only the leaves (no active subcategory) and drops the reserved one.
  static List<Category> _toLeaves(List<Category> active) {
    final parentIds = active.map((c) => c.parentId).whereType<String>().toSet();
    return active
        .where((c) => c.id != reservedCategoryId && !parentIds.contains(c.id))
        .toList();
  }

  @override
  Future<List<Category>> activeCategories() async {
    final rows = await _activeQuery().get();
    return rows.map(_toDomain).toList();
  }

  @override
  Stream<List<Category>> watchActiveCategories() =>
      _activeQuery().watch().map((rows) => rows.map(_toDomain).toList());

  @override
  Future<List<Category>> activeLeafCategories() async =>
      _toLeaves(await activeCategories());

  @override
  Stream<List<Category>> watchActiveLeafCategories() =>
      watchActiveCategories().map(_toLeaves);

  @override
  Future<Category> create({
    required UserRole actorRole,
    required String name,
    String? parentId,
  }) async {
    _requireAdmin(actorRole);
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const InvalidCategoryOperationException('The name cannot be empty.');
    }
    if (parentId != null) {
      await _requireExisting(parentId);
    }
    final id = generateUuid();
    await _db.into(_db.categories).insert(
          data.CategoriesCompanion.insert(
            id: id,
            name: trimmed,
            parentId: Value(parentId),
            updatedAt: _hlcClock.issue(),
            updatedBy: _device,
          ),
        );
    return Category(id: id, name: trimmed, parentId: parentId, active: true);
  }

  @override
  Future<void> rename({
    required UserRole actorRole,
    required String id,
    required String name,
  }) async {
    _requireAdmin(actorRole);
    _requireNotReserved(id);
    await _requireExisting(id);
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const InvalidCategoryOperationException('The name cannot be empty.');
    }
    await _writeCategory(id, name: Value(trimmed));
  }

  @override
  Future<void> deactivate({
    required UserRole actorRole,
    required String id,
  }) async {
    _requireAdmin(actorRole);
    _requireNotReserved(id);
    await _requireExisting(id);
    await _writeCategory(id, active: const Value(false));
  }

  @override
  Future<void> delete({
    required UserRole actorRole,
    required String id,
  }) async {
    _requireAdmin(actorRole);
    _requireNotReserved(id);
    await _requireExisting(id);
    if (await _hasReceipts(id)) {
      throw CategoryHasReceiptsException(id);
    }
    if (await _hasActiveChildren(id)) {
      throw CategoryHasChildrenException(id);
    }
    await _writeCategory(id,
        deleted: const Value(true), active: const Value(false));
  }

  @override
  Future<void> merge({
    required UserRole actorRole,
    required String sourceId,
    required String destinationId,
  }) async {
    _requireAdmin(actorRole);
    _requireNotReserved(sourceId);
    if (sourceId == destinationId) {
      throw const InvalidCategoryOperationException(
          'A category cannot be merged into itself.');
    }
    await _requireExisting(sourceId);
    await _requireExisting(destinationId);

    // One HLC for the whole merge: it is a single logical event, and each row
    // it touches is a distinct id, so sharing the stamp causes no conflict.
    final stamp = _hlcClock.issue();
    await _db.transaction(() async {
      await (_db.update(_db.receiptItems)
            ..where((t) => t.categoryId.equals(sourceId)))
          .write(data.ReceiptItemsCompanion(
        categoryId: Value(destinationId),
        updatedAt: Value(stamp),
        updatedBy: Value(_device),
      ));
      await (_db.update(_db.productCatalogs)
            ..where((t) => t.categoryId.equals(sourceId)))
          .write(data.ProductCatalogsCompanion(
        categoryId: Value(destinationId),
        updatedAt: Value(stamp),
        updatedBy: Value(_device),
      ));
      await (_db.update(_db.categoryRules)
            ..where((t) => t.categoryId.equals(sourceId)))
          .write(data.CategoryRulesCompanion(
        categoryId: Value(destinationId),
        updatedAt: Value(stamp),
        updatedBy: Value(_device),
      ));
      // Reparent the source's subcategories onto the destination.
      await (_db.update(_db.categories)
            ..where((t) => t.parentId.equals(sourceId)))
          .write(data.CategoriesCompanion(
        parentId: Value(destinationId),
        updatedAt: Value(stamp),
        updatedBy: Value(_device),
      ));
      // Deactivate the source.
      await (_db.update(_db.categories)
            ..where((t) => t.id.equals(sourceId)))
          .write(data.CategoriesCompanion(
        active: const Value(false),
        updatedAt: Value(stamp),
        updatedBy: Value(_device),
      ));
    });
  }

  // --- helpers ---------------------------------------------------------------

  Category _toDomain(data.Category row) => Category(
        id: row.id,
        name: row.name,
        parentId: row.parentId,
        active: row.active,
      );

  void _requireAdmin(UserRole actorRole) {
    if (actorRole != UserRole.admin) {
      throw const AdminRequiredException();
    }
  }

  void _requireNotReserved(String id) {
    if (id == reservedCategoryId) {
      throw ReservedCategoryException(id);
    }
  }

  /// Ensures a non-deleted category with [id] exists; returns its row.
  Future<data.Category> _requireExisting(String id) async {
    final row = await (_db.select(_db.categories)
          ..where((t) => t.id.equals(id) & t.deleted.equals(false)))
        .getSingleOrNull();
    if (row == null) {
      throw CategoryNotFoundException(id);
    }
    return row;
  }

  /// Applies a stamped single-row update to category [id].
  Future<void> _writeCategory(
    String id, {
    Value<String> name = const Value.absent(),
    Value<bool> active = const Value.absent(),
    Value<bool> deleted = const Value.absent(),
  }) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
      data.CategoriesCompanion(
        name: name,
        active: active,
        deleted: deleted,
        updatedAt: Value(_hlcClock.issue()),
        updatedBy: Value(_device),
      ),
    );
  }

  Future<bool> _hasReceipts(String categoryId) async {
    final count = _db.receiptItems.id.count();
    final query = _db.selectOnly(_db.receiptItems)
      ..addColumns([count])
      ..where(_db.receiptItems.categoryId.equals(categoryId) &
          _db.receiptItems.deleted.equals(false));
    final row = await query.getSingle();
    return (row.read(count) ?? 0) > 0;
  }

  Future<bool> _hasActiveChildren(String categoryId) async {
    final count = _db.categories.id.count();
    final query = _db.selectOnly(_db.categories)
      ..addColumns([count])
      ..where(_db.categories.parentId.equals(categoryId) &
          _db.categories.active.equals(true) &
          _db.categories.deleted.equals(false));
    final row = await query.getSingle();
    return (row.read(count) ?? 0) > 0;
  }
}
