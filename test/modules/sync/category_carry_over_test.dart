import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/modules/sync/domain/category_carry_over.dart';

/// Pure tests for the hand-picked category carry-over (T-28, D7). Both phones,
/// given the same two item lists, must produce the same plan.

String _hlc({
  required int physical,
  int counter = 0,
  String node = 'dev',
}) =>
    Hlc(physical: physical, counter: counter, nodeId: node).toText();

ItemSnapshot _item({
  required String id,
  int? lineNumber,
  String? code,
  double quantity = 1,
  int total = 1000,
  String? categoryId,
  String source = 'USER',
  String? updatedAt,
}) =>
    ItemSnapshot(
      id: id,
      lineNumber: lineNumber,
      code: code,
      quantity: quantity,
      totalPriceCents: total,
      categoryId: categoryId,
      categorySource: source,
      updatedAt: updatedAt ?? _hlc(physical: 1000),
    );

void main() {
  const carry = CategoryCarryOver();

  test('line number + coinciding data: survivor adopts the hand-picked category',
      () {
    final plan = carry.compute(
      survivorItems: [
        _item(id: 's1', lineNumber: 1, code: 'A', source: 'AI', categoryId: 'ai'),
      ],
      loserItems: [
        _item(
            id: 'l1',
            lineNumber: 1,
            code: 'A',
            source: 'USER',
            categoryId: 'chosen',
            updatedAt: _hlc(physical: 2000, counter: 3, node: 'n')),
      ],
    );

    expect(plan.updates.single.itemId, 's1');
    expect(plan.updates.single.categoryId, 'chosen');
    // Successor of the greater HLC (the loser's): same time/node, counter + 1.
    expect(plan.updates.single.updatedAt,
        _hlc(physical: 2000, counter: 4, node: 'n'));
    expect(plan.updates.single.updatedBy, 'n');
    expect(plan.lostCount, 0);
  });

  test('both hand-picked: the greater HLC wins; the smaller is ignored', () {
    final survivorNewer = carry.compute(
      survivorItems: [
        _item(
            id: 's1',
            lineNumber: 1,
            categoryId: 'survivor',
            source: 'USER',
            updatedAt: _hlc(physical: 9000)),
      ],
      loserItems: [
        _item(
            id: 'l1',
            lineNumber: 1,
            categoryId: 'loser',
            source: 'USER',
            updatedAt: _hlc(physical: 1000)),
      ],
    );
    expect(survivorNewer.updates, isEmpty, reason: 'survivor is newer');
    expect(survivorNewer.lostCount, 0, reason: 'a resolved pair is not a loss');

    final loserNewer = carry.compute(
      survivorItems: [
        _item(
            id: 's1',
            lineNumber: 1,
            categoryId: 'survivor',
            source: 'USER',
            updatedAt: _hlc(physical: 1000)),
      ],
      loserItems: [
        _item(
            id: 'l1',
            lineNumber: 1,
            categoryId: 'loser',
            source: 'USER',
            updatedAt: _hlc(physical: 9000)),
      ],
    );
    expect(loserNewer.updates.single.categoryId, 'loser');
  });

  test('line numbers match but data differs: falls through to the backup', () {
    // Same line number, different total → no line-number pairing. The backup
    // keys by (code, quantity, total), which also differs → no match → lost.
    final plan = carry.compute(
      survivorItems: [
        _item(id: 's1', lineNumber: 1, code: 'A', total: 500, source: 'AI'),
      ],
      loserItems: [
        _item(
            id: 'l1',
            lineNumber: 1,
            code: 'A',
            total: 999,
            source: 'USER',
            categoryId: 'chosen'),
      ],
    );
    expect(plan.updates, isEmpty);
    expect(plan.lostCount, 1);
  });

  test('backup match by (code, quantity, total) when unique in both', () {
    final plan = carry.compute(
      survivorItems: [
        _item(id: 's1', code: 'X', quantity: 2, total: 300, source: 'AI'),
      ],
      loserItems: [
        _item(
            id: 'l1',
            code: 'X',
            quantity: 2,
            total: 300,
            source: 'USER',
            categoryId: 'chosen'),
      ],
    );
    expect(plan.updates.single.itemId, 's1');
    expect(plan.updates.single.categoryId, 'chosen');
  });

  test('ambiguous backup (two identical donors) does not pair', () {
    final plan = carry.compute(
      survivorItems: [
        _item(id: 's1', code: 'X', total: 300, source: 'AI', categoryId: 'ai1'),
        _item(id: 's2', code: 'X', total: 300, source: 'AI', categoryId: 'ai2'),
      ],
      loserItems: [
        _item(id: 'l1', code: 'X', total: 300, source: 'USER', categoryId: 'c1'),
        _item(id: 'l2', code: 'X', total: 300, source: 'USER', categoryId: 'c2'),
      ],
    );
    expect(plan.updates, isEmpty, reason: 'not unique in either side');
    expect(plan.lostCount, 2);
  });

  test('different codes never match', () {
    final plan = carry.compute(
      survivorItems: [_item(id: 's1', code: 'A', source: 'AI')],
      loserItems: [
        _item(id: 'l1', code: 'B', source: 'USER', categoryId: 'chosen'),
      ],
    );
    expect(plan.updates, isEmpty);
    expect(plan.lostCount, 1);
  });

  test('one has a code and the other does not: no match', () {
    final plan = carry.compute(
      survivorItems: [_item(id: 's1', code: 'A', source: 'AI')],
      loserItems: [
        _item(id: 'l1', code: null, source: 'USER', categoryId: 'chosen'),
      ],
    );
    expect(plan.updates, isEmpty);
    expect(plan.lostCount, 1);
  });

  test('idempotent: survivor already has the loser category → no update', () {
    final plan = carry.compute(
      survivorItems: [
        _item(id: 's1', lineNumber: 1, code: 'A', source: 'USER', categoryId: 'chosen'),
      ],
      loserItems: [
        _item(
            id: 'l1',
            lineNumber: 1,
            code: 'A',
            source: 'USER',
            categoryId: 'chosen',
            updatedAt: _hlc(physical: 9000)),
      ],
    );
    expect(plan.updates, isEmpty);
    expect(plan.lostCount, 0);
  });

  test('a lost category already present on another survivor item is not counted',
      () {
    final plan = carry.compute(
      survivorItems: [
        // No pairing possible (different code), but it already carries 'chosen'.
        _item(id: 's1', code: 'Z', source: 'AI', categoryId: 'chosen'),
      ],
      loserItems: [
        _item(id: 'l1', code: 'A', source: 'USER', categoryId: 'chosen'),
      ],
    );
    expect(plan.updates, isEmpty);
    expect(plan.lostCount, 0, reason: 'category survives elsewhere on the ticket');
  });

  test('non-hand-picked loser categories are never carried over', () {
    final plan = carry.compute(
      survivorItems: [_item(id: 's1', lineNumber: 1, code: 'A', source: 'AI')],
      loserItems: [
        _item(
            id: 'l1',
            lineNumber: 1,
            code: 'A',
            source: 'AI',
            categoryId: 'ai-guess'),
      ],
    );
    expect(plan.updates, isEmpty);
    expect(plan.lostCount, 0);
  });

  test('HLC successor handles counter overflow (next millisecond, counter 0)',
      () {
    final plan = carry.compute(
      survivorItems: [
        _item(id: 's1', lineNumber: 1, source: 'AI', categoryId: 'ai'),
      ],
      loserItems: [
        _item(
            id: 'l1',
            lineNumber: 1,
            source: 'USER',
            categoryId: 'chosen',
            updatedAt: _hlc(physical: 5000, counter: Hlc.maxCounter, node: 'n')),
      ],
    );
    expect(plan.updates.single.updatedAt,
        _hlc(physical: 5001, counter: 0, node: 'n'));
  });

  test('order independence: shuffling the inputs yields the same plan', () {
    final a = _item(id: 'l1', code: 'X', total: 100, source: 'USER', categoryId: 'c1');
    final b = _item(id: 'l2', code: 'Y', total: 200, source: 'USER', categoryId: 'c2');
    final sa = _item(id: 's1', code: 'X', total: 100, source: 'AI');
    final sb = _item(id: 's2', code: 'Y', total: 200, source: 'AI');

    final plan1 = carry.compute(survivorItems: [sa, sb], loserItems: [a, b]);
    final plan2 = carry.compute(survivorItems: [sb, sa], loserItems: [b, a]);

    String key(CategoryUpdate u) => '${u.itemId}:${u.categoryId}';
    expect(plan1.updates.map(key).toSet(), plan2.updates.map(key).toSet());
    expect(plan1.updates.length, 2);
  });
}
