import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/modules/receipts/data/category_rule_lookup.dart';

void main() {
  late appdb.AppDatabase db;
  setUp(() => db = appdb.AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> seed(String keyword, String categoryId, {bool deleted = false}) =>
      db.into(db.categoryRules).insert(
            appdb.CategoryRulesCompanion.insert(
              id: 'r-$keyword',
              updatedAt: '1',
              updatedBy: 'dev',
              keyword: keyword,
              categoryId: categoryId,
              deleted: deleted ? const Value(true) : const Value.absent(),
            ),
          );

  test('rules() returns active rules, longest keyword first', () async {
    await seed('arroz', 'cat-1');
    await seed('arroz branco', 'cat-2');
    await seed('cafe', 'cat-3', deleted: true);

    final rules = await CategoryRuleLookup(db).rules();
    expect(rules.map((r) => r.keyword), ['arroz branco', 'arroz']);
  });

  test('match() is case-insensitive and finds a substring', () {
    final rules = [
      (keyword: 'arroz', categoryId: 'cat-1'),
    ];
    expect(CategoryRuleLookup.match(rules, 'ARROZ TIO JOAO'), 'cat-1');
    expect(CategoryRuleLookup.match(rules, 'Feijao'), isNull);
  });

  test('match() prefers the first (longest) rule', () {
    final rules = [
      (keyword: 'arroz branco', categoryId: 'cat-2'),
      (keyword: 'arroz', categoryId: 'cat-1'),
    ];
    expect(CategoryRuleLookup.match(rules, 'ARROZ BRANCO 5KG'), 'cat-2');
  });

  test('match() ignores empty keywords', () {
    final rules = [(keyword: '   ', categoryId: 'cat-x')];
    expect(CategoryRuleLookup.match(rules, 'anything'), isNull);
  });
}
