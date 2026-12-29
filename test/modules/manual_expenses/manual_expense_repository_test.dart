import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/database/app_database.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/categories/categories.dart' show reservedCategoryId;
import 'package:monatiza/modules/manual_expenses/data/manual_expense_repository_drift.dart';
import 'package:monatiza/modules/manual_expenses/domain/manual_expense_draft.dart';
import 'package:monatiza/modules/manual_expenses/domain/manual_expense_exceptions.dart';

void main() {
  late AppDatabase db;
  late ManualExpenseRepositoryDrift repo;

  Future<void> addCategory(String id,
      {bool active = true, String name = 'Comida'}) async {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            id: id,
            name: name,
            updatedAt: '1',
            updatedBy: 'seed',
            active: Value(active),
          ),
        );
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final clock = HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 19)));
    repo = ManualExpenseRepositoryDrift(
      database: db,
      clock: clock,
      deviceId: 'dev',
      userId: 'u1',
    );
    await addCategory('cat1');
  });
  tearDown(() => db.close());

  ManualExpenseDraft draft({
    String description = 'Café',
    int amountCents = 2390,
    String categoryId = 'cat1',
    String? paymentMethod = 'Cartão de Débito',
    String? note = 'Observação',
  }) =>
      ManualExpenseDraft(
        description: description,
        amountCents: amountCents,
        date: DateTime(2026, 12, 19),
        categoryId: categoryId,
        paymentMethod: paymentMethod,
        note: note,
      );

  test('saves a MANUAL receipt with a single line', () async {
    final id = await repo.add(draft());

    final receipts = await db.select(db.receipts).get();
    expect(receipts.length, 1);
    final r = receipts.single;
    expect(r.id, id);
    expect(r.source, 'MANUAL');
    expect(r.extractionSource, 'MANUAL');
    expect(r.userId, 'u1');
    expect(r.totalCents, 2390);
    expect(r.paymentMethod, 'Cartão de Débito');
    expect(r.note, 'Observação');
    expect(r.issuedAt, startsWith('2026-12-19T00:00:00.000'));
    expect(BrDate.hasTimeZone(r.issuedAt), isTrue);

    final items = await db.select(db.receiptItems).get();
    expect(items.length, 1);
    final item = items.single;
    expect(item.receiptId, id);
    expect(item.description, 'Café');
    expect(item.quantity, 1);
    expect(item.unit, 'UN');
    expect(item.unitPriceCents, 2390);
    expect(item.totalPriceCents, 2390);
    expect(item.categoryId, 'cat1');
    expect(item.categorySource, 'USER');
    expect(item.lineNumber, 1); // single manual line is position 1 (T-25)
  });

  test('stores blank optional fields as null', () async {
    await repo.add(draft(paymentMethod: '   ', note: ''));
    final r = (await db.select(db.receipts).get()).single;
    expect(r.paymentMethod, isNull);
    expect(r.note, isNull);
  });

  test('rejects an empty description', () async {
    expect(
      () => repo.add(draft(description: '   ')),
      throwsA(isA<EmptyDescriptionException>()),
    );
  });

  test('rejects a non-positive amount', () async {
    expect(
      () => repo.add(draft(amountCents: 0)),
      throwsA(isA<InvalidAmountException>()),
    );
  });

  test('rejects a missing category', () async {
    expect(
      () => repo.add(draft(categoryId: 'nope')),
      throwsA(isA<InvalidCategoryException>()),
    );
  });

  test('rejects an inactive category', () async {
    await addCategory('inactive', active: false);
    expect(
      () => repo.add(draft(categoryId: 'inactive')),
      throwsA(isA<InvalidCategoryException>()),
    );
  });

  test('rejects the reserved category', () async {
    await addCategory(reservedCategoryId, name: 'Sem categoria');
    expect(
      () => repo.add(draft(categoryId: reservedCategoryId)),
      throwsA(isA<InvalidCategoryException>()),
    );
  });

  test('does not save anything when validation fails', () async {
    await expectLater(
      () => repo.add(draft(description: '')),
      throwsA(isA<ManualExpenseException>()),
    );
    expect((await db.select(db.receipts).get()), isEmpty);
    expect((await db.select(db.receiptItems).get()), isEmpty);
  });
}
