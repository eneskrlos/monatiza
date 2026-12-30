import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/categories/categories.dart';
import 'package:monatiza/modules/manual_expenses/manual_expenses.dart';
import 'package:monatiza/modules/receipts/data/receipt_repository_drift.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

class FakeManualExpenseRepository implements ManualExpenseRepository {
  ManualExpenseDraft? lastDraft;
  int calls = 0;

  @override
  Future<String> add(ManualExpenseDraft draft) async {
    calls++;
    lastDraft = draft;
    return 'receipt-id';
  }
}

Widget _harness(FakeManualExpenseRepository repo, appdb.AppDatabase db) {
  final categories = <Category>[
    const Category(id: 'cat1', name: 'Comida', parentId: null, active: true),
    const Category(
        id: reservedCategoryId,
        name: 'Sem categoria',
        parentId: null,
        active: true),
  ];
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      activeCategoriesProvider.overrideWith((ref) => Stream.value(categories)),
      manualExpenseRepositoryProvider.overrideWith((ref) async => repo),
    ],
    child: MaterialApp(
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => FTheme(
        data: FTheme.neutral.light.touch,
        child: child!,
      ),
      home: const NewExpenseScreen(),
    ),
  );
}

Future<void> _enter(WidgetTester tester, Key key, String text) async {
  final editable = find.descendant(
    of: find.byKey(key),
    matching: find.byType(EditableText),
  );
  await tester.enterText(editable, text);
}

void main() {
  late appdb.AppDatabase db;
  setUp(() => db = appdb.AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  testWidgets('excludes the reserved category from the selector',
      (tester) async {
    await tester.pumpWidget(_harness(FakeManualExpenseRepository(), db));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('field_category')));
    await tester.pumpAndSettle();

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Sem categoria'), findsNothing);
  });

  testWidgets('shows validation errors and does not save an empty form',
      (tester) async {
    final repo = FakeManualExpenseRepository();
    await tester.pumpWidget(_harness(repo, db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Obrigatório'), findsWidgets);
    expect(find.text('Selecione uma categoria'), findsOneWidget);
    expect(repo.calls, 0);
  });

  testWidgets('saves a valid manual expense', (tester) async {
    final repo = FakeManualExpenseRepository();
    await tester.pumpWidget(_harness(repo, db));
    await tester.pumpAndSettle();

    await _enter(tester, const Key('field_description'), 'Café');
    await _enter(tester, const Key('field_amount'), '23,90');

    await tester.tap(find.byKey(const Key('field_category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.lastDraft, isNotNull);
    expect(repo.lastDraft!.description, 'Café');
    expect(repo.lastDraft!.amountCents, 2390);
    expect(repo.lastDraft!.categoryId, 'cat1');
  });

  testWidgets('warns about a possible duplicate and cancels (T-28)',
      (tester) async {
    // Seed a manual expense for today with the same description and total.
    final seedRepo = ReceiptRepositoryDrift(
      database: db,
      clock: HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 20))),
      deviceId: 'dev',
      userId: 'user-1',
    );
    await seedRepo.save(ConfirmedReceipt(
      source: 'MANUAL',
      extractionSource: 'MANUAL',
      issuedAt: BrDate.isoLocalMidnight(DateTime.now()),
      totalCents: 2390,
      items: [
        ReceiptItemReview(
          description: 'Café',
          quantity: 1,
          unit: 'UN',
          unitPriceCents: 2390,
          totalPriceCents: 2390,
          categoryId: 'cat1',
          categorySource: CategorySource.user,
        ),
      ],
    ));

    final repo = FakeManualExpenseRepository();
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.pumpWidget(_harness(repo, db));
    await tester.pumpAndSettle();

    await _enter(tester, const Key('field_description'), 'Café');
    await _enter(tester, const Key('field_amount'), '23,90');
    await tester.tap(find.byKey(const Key('field_category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Comida').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text(l10n.dupTitle), findsOneWidget);
    await tester.tap(find.text(l10n.reviewReviewAction));
    await tester.pumpAndSettle();
    expect(repo.calls, 0); // "Revisar" did not save
  });
}
