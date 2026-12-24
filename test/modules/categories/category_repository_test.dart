import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/categories/data/category_repository_drift.dart';
import 'package:monatiza/modules/categories/domain/category_exceptions.dart';
import 'package:monatiza/modules/categories/domain/initial_categories.dart';
import 'package:monatiza/modules/categories/domain/user_role.dart';

void main() {
  late appdb.AppDatabase db;
  late CategoryRepositoryDrift repo;

  setUp(() {
    db = appdb.AppDatabase(NativeDatabase.memory());
    final clock = HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 19)));
    repo = CategoryRepositoryDrift(database: db, clock: clock, deviceId: 'dev');
  });
  tearDown(() => db.close());

  const admin = UserRole.admin;
  const member = UserRole.member;

  // Inserts a receipt item pointing at [categoryId] (no FKs, D-28).
  Future<void> addReceiptItem(String categoryId) async {
    await db.into(db.receiptItems).insert(
          appdb.ReceiptItemsCompanion.insert(
            id: 'item-$categoryId',
            updatedAt: '1',
            updatedBy: 'dev',
            receiptId: 'r1',
            description: 'X',
            quantity: 1,
            unit: 'UN',
            unitPriceCents: 100,
            totalPriceCents: 100,
            categorySource: 'USER',
            categoryId: Value(categoryId),
          ),
        );
  }

  Future<bool> isDeleted(String id) async {
    final row = await (db.select(db.categories)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row?.deleted ?? false;
  }

  group('seedInitialCategories', () {
    test('seeds section 7 and is idempotent', () async {
      await repo.seedInitialCategories();
      var all = await repo.activeCategories();
      expect(all.length, initialCategories.length);

      // A second call inserts nothing new.
      await repo.seedInitialCategories();
      all = await repo.activeCategories();
      expect(all.length, initialCategories.length);

      // Reserved category is present, with a fixed id.
      expect(all.any((c) => c.id == reservedCategoryId), isTrue);
      // Subcategories keep their parent.
      final supermercado = all.firstWhere((c) => c.name == 'Supermercado');
      expect(all.any((c) => c.parentId == supermercado.id && c.name == 'Comida'),
          isTrue);
    });

    test('seed rows carry the minimal HLC so real edits win', () async {
      await repo.seedInitialCategories();
      final row = await (db.select(db.categories)
            ..where((t) => t.id.equals(reservedCategoryId)))
          .getSingle();
      expect(row.updatedAt, seedHlc);
    });
  });

  group('activeLeafCategories', () {
    test('returns leaves only, excluding the reserved category', () async {
      await repo.seedInitialCategories();
      final leaves = await repo.activeLeafCategories();
      // 3 parents (Gastos fixos, Variáveis, Supermercado) and the reserved
      // category are excluded from the 22 seeded.
      expect(leaves.length, initialCategories.length - 4);
      expect(leaves.any((c) => c.id == reservedCategoryId), isFalse);
      expect(leaves.any((c) => c.name == 'Supermercado'), isFalse);
      expect(leaves.any((c) => c.name == 'Comida'), isTrue);
    });
  });

  group('create', () {
    test('creates a top-level category and a subcategory', () async {
      final parent = await repo.create(actorRole: admin, name: 'Nova');
      final child = await repo.create(
          actorRole: admin, name: 'Filha', parentId: parent.id);
      expect(child.parentId, parent.id);

      final all = await repo.activeCategories();
      expect(all.any((c) => c.id == parent.id), isTrue);
      expect(all.any((c) => c.id == child.id), isTrue);
    });

    test('rejects a non-admin actor', () async {
      expect(
        () => repo.create(actorRole: member, name: 'X'),
        throwsA(isA<AdminRequiredException>()),
      );
    });

    test('rejects an empty name', () async {
      expect(
        () => repo.create(actorRole: admin, name: '   '),
        throwsA(isA<InvalidCategoryOperationException>()),
      );
    });

    test('rejects a missing parent', () async {
      expect(
        () => repo.create(actorRole: admin, name: 'X', parentId: 'nope'),
        throwsA(isA<CategoryNotFoundException>()),
      );
    });
  });

  group('rename', () {
    test('renames a category', () async {
      final c = await repo.create(actorRole: admin, name: 'Antigo');
      await repo.rename(actorRole: admin, id: c.id, name: 'Novo');
      final all = await repo.activeCategories();
      expect(all.firstWhere((x) => x.id == c.id).name, 'Novo');
    });

    test('refuses to rename the reserved category', () async {
      await repo.seedInitialCategories();
      expect(
        () => repo.rename(
            actorRole: admin, id: reservedCategoryId, name: 'Outro'),
        throwsA(isA<ReservedCategoryException>()),
      );
    });

    test('rejects a non-admin actor', () async {
      final c = await repo.create(actorRole: admin, name: 'A');
      expect(
        () => repo.rename(actorRole: member, id: c.id, name: 'B'),
        throwsA(isA<AdminRequiredException>()),
      );
    });
  });

  group('deactivate', () {
    test('hides the category from the active list', () async {
      final c = await repo.create(actorRole: admin, name: 'A');
      await repo.deactivate(actorRole: admin, id: c.id);
      final all = await repo.activeCategories();
      expect(all.any((x) => x.id == c.id), isFalse);
      // It is kept, not deleted.
      expect(await isDeleted(c.id), isFalse);
    });

    test('refuses to deactivate the reserved category', () async {
      await repo.seedInitialCategories();
      expect(
        () => repo.deactivate(actorRole: admin, id: reservedCategoryId),
        throwsA(isA<ReservedCategoryException>()),
      );
    });
  });

  group('delete', () {
    test('deletes a category with no receipts', () async {
      final c = await repo.create(actorRole: admin, name: 'A');
      await repo.delete(actorRole: admin, id: c.id);
      expect(await isDeleted(c.id), isTrue);
    });

    test('a category with receipts is not deleted (RF-07.2)', () async {
      final c = await repo.create(actorRole: admin, name: 'A');
      await addReceiptItem(c.id);
      expect(
        () => repo.delete(actorRole: admin, id: c.id),
        throwsA(isA<CategoryHasReceiptsException>()),
      );
      expect(await isDeleted(c.id), isFalse);
    });

    test('a category with active children is not deleted', () async {
      final parent = await repo.create(actorRole: admin, name: 'P');
      await repo.create(actorRole: admin, name: 'C', parentId: parent.id);
      expect(
        () => repo.delete(actorRole: admin, id: parent.id),
        throwsA(isA<CategoryHasChildrenException>()),
      );
    });

    test('refuses to delete the reserved category', () async {
      await repo.seedInitialCategories();
      expect(
        () => repo.delete(actorRole: admin, id: reservedCategoryId),
        throwsA(isA<ReservedCategoryException>()),
      );
    });
  });

  group('merge', () {
    test('moves items, catalog, rules and children, then deactivates source',
        () async {
      final source = await repo.create(actorRole: admin, name: 'Origem');
      final dest = await repo.create(actorRole: admin, name: 'Destino');
      final child =
          await repo.create(actorRole: admin, name: 'Filha', parentId: source.id);
      await addReceiptItem(source.id);
      await db.into(db.productCatalogs).insert(
            appdb.ProductCatalogsCompanion.insert(
              id: 'pc1',
              updatedAt: '1',
              updatedBy: 'dev',
              cnpj: 'c',
              code: 'k',
              categoryId: source.id,
            ),
          );
      await db.into(db.categoryRules).insert(
            appdb.CategoryRulesCompanion.insert(
              id: 'cr1',
              updatedAt: '1',
              updatedBy: 'dev',
              keyword: 'kw',
              categoryId: source.id,
            ),
          );

      await repo.merge(
          actorRole: admin, sourceId: source.id, destinationId: dest.id);

      final item = await (db.select(db.receiptItems)
            ..where((t) => t.id.equals('item-${source.id}')))
          .getSingle();
      expect(item.categoryId, dest.id);

      final pc = await (db.select(db.productCatalogs)
            ..where((t) => t.id.equals('pc1')))
          .getSingle();
      expect(pc.categoryId, dest.id);

      final cr = await (db.select(db.categoryRules)
            ..where((t) => t.id.equals('cr1')))
          .getSingle();
      expect(cr.categoryId, dest.id);

      final reparented = await (db.select(db.categories)
            ..where((t) => t.id.equals(child.id)))
          .getSingle();
      expect(reparented.parentId, dest.id);

      final all = await repo.activeCategories();
      expect(all.any((c) => c.id == source.id), isFalse,
          reason: 'the source is deactivated');
      expect(all.any((c) => c.id == dest.id), isTrue);
    });

    test('rejects merging a category into itself', () async {
      final c = await repo.create(actorRole: admin, name: 'A');
      expect(
        () => repo.merge(actorRole: admin, sourceId: c.id, destinationId: c.id),
        throwsA(isA<InvalidCategoryOperationException>()),
      );
    });

    test('refuses to merge the reserved category as source', () async {
      await repo.seedInitialCategories();
      final dest = await repo.create(actorRole: admin, name: 'D');
      expect(
        () => repo.merge(
            actorRole: admin,
            sourceId: reservedCategoryId,
            destinationId: dest.id),
        throwsA(isA<ReservedCategoryException>()),
      );
    });

    test('rejects a non-admin actor', () async {
      final a = await repo.create(actorRole: admin, name: 'A');
      final b = await repo.create(actorRole: admin, name: 'B');
      expect(
        () =>
            repo.merge(actorRole: member, sourceId: a.id, destinationId: b.id),
        throwsA(isA<AdminRequiredException>()),
      );
    });
  });

  group('reactive watches (T-23)', () {
    test('watchActiveCategories re-emits when a category is created', () async {
      await repo.seedInitialCategories();
      final emissions = <List<String>>[];
      final sub = repo
          .watchActiveCategories()
          .listen((list) => emissions.add(list.map((c) => c.name).toList()));

      // First emission is the current state.
      await pumpEventQueue();
      expect(emissions.length, 1);
      expect(emissions.last, isNot(contains('Nova')));

      await repo.create(actorRole: admin, name: 'Nova');
      await pumpEventQueue();

      expect(emissions.length, greaterThanOrEqualTo(2));
      expect(emissions.last, contains('Nova'));
      await sub.cancel();
    });

    test('watchActiveLeafCategories drops a deactivated category', () async {
      await repo.seedInitialCategories();
      final created = await repo.create(actorRole: admin, name: 'Temporária');
      final emissions = <List<String>>[];
      final sub = repo
          .watchActiveLeafCategories()
          .listen((list) => emissions.add(list.map((c) => c.name).toList()));

      await pumpEventQueue();
      expect(emissions.last, contains('Temporária'));

      await repo.deactivate(actorRole: admin, id: created.id);
      await pumpEventQueue();

      expect(emissions.last, isNot(contains('Temporária')));
      await sub.cancel();
    });

    test('watchActiveLeafCategories never includes the reserved category',
        () async {
      await repo.seedInitialCategories();
      final list = await repo.watchActiveLeafCategories().first;
      expect(list.where((c) => c.id == reservedCategoryId), isEmpty);
    });
  });
}
