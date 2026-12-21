import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/categories/data/category_rule_repository_drift.dart';
import 'package:monatiza/modules/categories/domain/category_exceptions.dart';
import 'package:monatiza/modules/categories/domain/user_role.dart';

void main() {
  late appdb.AppDatabase db;
  late CategoryRuleRepositoryDrift repo;

  setUp(() {
    db = appdb.AppDatabase(NativeDatabase.memory());
    final clock =
        HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 21)));
    repo = CategoryRuleRepositoryDrift(
      database: db,
      clock: clock,
      deviceId: 'dev',
    );
  });
  tearDown(() => db.close());

  // Seeds a category so the rule list JOIN can resolve its display name.
  Future<void> addCategory(String id, String name) async {
    await db.into(db.categories).insert(
          appdb.CategoriesCompanion.insert(
            id: id,
            updatedAt: '1',
            updatedBy: 'dev',
            name: name,
          ),
        );
  }

  const admin = UserRole.admin;
  const member = UserRole.member;

  test('create then list returns the rule with its category name', () async {
    await addCategory('c1', 'Mercado');

    await repo.create(actorRole: admin, keyword: 'leite', categoryId: 'c1');

    final rules = await repo.rules();
    expect(rules.length, 1);
    expect(rules.single.keyword, 'leite');
    expect(rules.single.categoryId, 'c1');
    expect(rules.single.categoryName, 'Mercado');
  });

  test('rules are listed longest keyword first', () async {
    await addCategory('c1', 'Mercado');
    await repo.create(actorRole: admin, keyword: 'pao', categoryId: 'c1');
    await repo.create(
      actorRole: admin,
      keyword: 'leite integral',
      categoryId: 'c1',
    );

    final rules = await repo.rules();
    expect(rules.map((r) => r.keyword).toList(), ['leite integral', 'pao']);
  });

  test('create trims the keyword and rejects an empty one', () async {
    await addCategory('c1', 'Mercado');

    await repo.create(actorRole: admin, keyword: '  leite  ', categoryId: 'c1');
    expect((await repo.rules()).single.keyword, 'leite');

    expect(
      () => repo.create(actorRole: admin, keyword: '   ', categoryId: 'c1'),
      throwsA(isA<InvalidCategoryOperationException>()),
    );
  });

  test('create requires an ADMIN actor', () async {
    await addCategory('c1', 'Mercado');

    expect(
      () => repo.create(actorRole: member, keyword: 'leite', categoryId: 'c1'),
      throwsA(isA<AdminRequiredException>()),
    );
    expect(await repo.rules(), isEmpty);
  });

  test('delete logically removes the rule and requires ADMIN', () async {
    await addCategory('c1', 'Mercado');
    await repo.create(actorRole: admin, keyword: 'leite', categoryId: 'c1');
    final id = (await repo.rules()).single.id;

    expect(
      () => repo.delete(actorRole: member, id: id),
      throwsA(isA<AdminRequiredException>()),
    );
    expect(await repo.rules(), isNotEmpty);

    await repo.delete(actorRole: admin, id: id);
    expect(await repo.rules(), isEmpty);

    // The row survives as a tombstone (deleted = 1) so it travels when syncing.
    final row = await (db.select(db.categoryRules)
          ..where((t) => t.id.equals(id)))
        .getSingle();
    expect(row.deleted, isTrue);
    expect(row.updatedBy, 'dev');
  });
}
