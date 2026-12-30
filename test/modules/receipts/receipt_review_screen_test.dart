import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/receipts/data/receipt_repository_drift.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show
        AiCategorizationRequest,
        AiCategorizationResult,
        AiCategorizer,
        AiCategorySuggestion;
import 'package:monatiza/modules/categories/categories.dart';
import 'package:monatiza/modules/receipts/data/category_rule_lookup.dart';
import 'package:monatiza/modules/receipts/data/product_catalog_lookup.dart';
import 'package:monatiza/modules/receipts/data/receipt_preparer.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_providers.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_review_screen.dart'
    show issuedAtForEditedDay;
import 'package:monatiza/modules/receipts/receipts.dart';
import 'package:monatiza/modules/receipts/domain/receipt_repository.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';

/// Not used in the photo path (every line already carries a suggestion).
class _UnusedCategorizer implements AiCategorizer {
  @override
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request) async =>
      throw StateError('should not be called');
}

class _FakeReceiptRepository implements ReceiptRepository {
  ConfirmedReceipt? last;
  int calls = 0;

  /// Access keys this fake reports as already stored (T-28).
  final Set<String> existing = {};

  @override
  Future<String> save(ConfirmedReceipt receipt) async {
    calls++;
    last = receipt;
    return 'receipt-id';
  }

  @override
  Future<bool> accessKeyExists(String accessKey) async =>
      existing.contains(accessKey);
}

/// Minimal category repository for the review screen: only [create] is used
/// (the "Criar categoria" button, T-23); it returns a category with a fixed id.
class _FakeCategoryRepository implements CategoryRepository {
  Category? created;

  @override
  Future<Category> create({
    required UserRole actorRole,
    required String name,
    String? parentId,
  }) async {
    created = Category(id: 'new-$name', name: name, parentId: parentId, active: true);
    return created!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('not used in this test: ${invocation.memberName}');
}

ReceiptItemDraft _item(String description) => ReceiptItemDraft(
      description: description,
      quantity: 1,
      unit: 'UN',
      unitPriceCents: 100,
      totalPriceCents: 100,
    );

Widget _harness(
  appdb.AppDatabase db,
  _FakeReceiptRepository repo,
  ReceiptReviewArgs args, {
  CategoryRepository? categoryRepo,
}) {
  final categories = <Category>[
    const Category(id: 'cat1', name: 'Comida', parentId: null, active: true),
    const Category(id: 'cat2', name: 'Limpeza', parentId: null, active: true),
    const Category(
        id: reservedCategoryId,
        name: 'Sem categoria',
        parentId: null,
        active: true),
  ];
  final leaves = categories.where((c) => c.id != reservedCategoryId).toList();

  final router = GoRouter(
    initialLocation: '/review',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SizedBox()),
      GoRoute(
        path: '/review',
        builder: (context, state) => ReceiptReviewScreen(args: args),
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      activeCategoriesProvider.overrideWith((ref) => Stream.value(categories)),
      activeLeafCategoriesProvider.overrideWith((ref) => Stream.value(leaves)),
      receiptPreparerProvider.overrideWith(
        (ref) async => ReceiptPreparer(
          catalog: ProductCatalogLookup(db),
          categoryRules: CategoryRuleLookup(db),
          categorizer: _UnusedCategorizer(),
        ),
      ),
      receiptRepositoryProvider.overrideWith((ref) async => repo),
      if (categoryRepo != null)
        categoryRepositoryProvider.overrideWith((ref) async => categoryRepo),
    ],
    child: MaterialApp.router(
      routerConfig: router,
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
    ),
  );
}

void main() {
  late appdb.AppDatabase db;
  setUp(() => db = appdb.AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  ReceiptReviewArgs photoArgs(
    List<AiCategorySuggestion> suggestions, {
    String issuedAt = '2026-12-11T09:17:46-03:00',
  }) =>
      ReceiptReviewArgs(
        draft: ReceiptDraft(
          items: [_item('Arroz'), _item('Sabão')],
          totalCents: 200,
          issuedAt: issuedAt,
          merchant: 'Loja',
        ),
        source: 'PHOTO',
        extractionSource: 'AI',
        suggestions: suggestions,
        useAi: true,
      );

  const bothCategorized = [
    AiCategorySuggestion(index: 0, category: 'Comida'),
    AiCategorySuggestion(index: 1, category: 'Limpeza'),
  ];

  testWidgets('renders the lines read from the receipt', (tester) async {
    final repo = _FakeReceiptRepository();
    await tester.pumpWidget(_harness(
      db,
      repo,
      photoArgs(const [
        AiCategorySuggestion(index: 0, category: 'Comida'),
        AiCategorySuggestion(index: 1, category: 'Limpeza'),
      ]),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Arroz'), findsOneWidget);
    expect(find.text('Sabão'), findsOneWidget);
    expect(find.text('Loja'), findsOneWidget);
  });

  testWidgets('saves a fully categorized receipt and navigates home',
      (tester) async {
    final repo = _FakeReceiptRepository();
    await tester.pumpWidget(_harness(
      db,
      repo,
      photoArgs(const [
        AiCategorySuggestion(index: 0, category: 'Comida'),
        AiCategorySuggestion(index: 1, category: 'Limpeza'),
      ]),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.last!.source, 'PHOTO');
    expect(repo.last!.items.length, 2);
  });

  testWidgets('asks for confirmation when a line is uncategorized',
      (tester) async {
    final repo = _FakeReceiptRepository();
    await tester.pumpWidget(_harness(
      db,
      repo,
      photoArgs(const [
        AiCategorySuggestion(index: 0, category: 'Comida'),
        AiCategorySuggestion(index: 1, category: 'Sem categoria'),
      ]),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    // The confirmation dialog appeared; cancelling does not save.
    expect(find.textContaining('sem categoria'), findsWidgets);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repo.calls, 0);
  });

  testWidgets('a category created from the review is selectable at once (T-23)',
      (tester) async {
    final repo = _FakeReceiptRepository();
    final catRepo = _FakeCategoryRepository();
    await tester.pumpWidget(_harness(
      db,
      repo,
      photoArgs(const [
        AiCategorySuggestion(index: 0, category: 'Comida'),
        AiCategorySuggestion(index: 1, category: 'Sem categoria'),
      ]),
      categoryRepo: catRepo,
    ));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));

    // The uncategorized line offers to create a category; "Farmácia" does not
    // exist yet in the (static) category lists.
    expect(find.widgetWithText(FButton, l10n.reviewCreateCategory),
        findsOneWidget);
    expect(find.text('Farmácia'), findsNothing);

    await tester.tap(find.widgetWithText(FButton, l10n.reviewCreateCategory));
    await tester.pumpAndSettle();
    // Scope to the dialog so enterText lands in its field, not the FSelect's.
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Farmácia',
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, l10n.saveButton),
      ),
    );
    await tester.pumpAndSettle();

    // The category was created and assigned to that line with no restart: the
    // line is no longer uncategorized, so its "create" button is gone.
    expect(catRepo.created, isNotNull);
    expect(catRepo.created!.name, 'Farmácia');
    expect(find.widgetWithText(FButton, l10n.reviewCreateCategory), findsNothing);
  });

  testWidgets('shows the emission date read from the receipt', (tester) async {
    await tester.pumpWidget(_harness(db, _FakeReceiptRepository(),
        photoArgs(bothCategorized, issuedAt: '2026-12-11T00:00:00-03:00')));
    await tester.pumpAndSettle();

    expect(find.textContaining('11/12/2026'), findsOneWidget);
  });

  testWidgets('a response with only a date can be saved (T-22 full flow)',
      (tester) async {
    // The parser turns a date-only AI answer into midnight; saving must work.
    final repo = _FakeReceiptRepository();
    await tester.pumpWidget(_harness(db, repo,
        photoArgs(bothCategorized, issuedAt: '2026-12-11T00:00:00-03:00')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.last!.issuedAt, '2026-12-11T00:00:00-03:00');
  });

  testWidgets('an empty date blocks saving and asks for it (T-22)',
      (tester) async {
    final repo = _FakeReceiptRepository();
    await tester.pumpWidget(
        _harness(db, repo, photoArgs(bothCategorized, issuedAt: '')));
    await tester.pumpAndSettle();

    expect(find.text('Informe a data do ticket.'), findsOneWidget);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Informe a data do ticket para salvar.'), findsOneWidget);
    expect(repo.calls, 0);
  });

  testWidgets('a future date blocks saving (T-22)', (tester) async {
    final repo = _FakeReceiptRepository();
    await tester.pumpWidget(_harness(db, repo,
        photoArgs(bothCategorized, issuedAt: '2099-01-01T10:00:00-03:00')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('futura'), findsOneWidget);
    expect(repo.calls, 0);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(repo.calls, 0);
  });

  // ── Access key (T-28) ──────────────────────────────────────────────────────

  const validKey = '35261212ABC34501DE35650010000000011123456781';
  const invalidKey = '35261212ABC34501DE35650010000000011123456782'; // bad DV

  ReceiptReviewArgs keyArgs(String? accessKey) => ReceiptReviewArgs(
        draft: ReceiptDraft(
          items: [_item('Arroz'), _item('Sabão')],
          totalCents: 200,
          issuedAt: '2026-12-11T09:17:46-03:00',
          merchant: 'Loja',
          accessKey: accessKey,
        ),
        source: 'PHOTO',
        extractionSource: 'AI',
        suggestions: bothCategorized,
        useAi: true,
      );

  testWidgets('a valid access key shows no banner and is saved normalized',
      (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    // Spaced + lower-case: it must be stored normalized.
    await tester.pumpWidget(_harness(db, repo,
        keyArgs('3526 1212 abc3 4501 de35 6500 1000 0000 0111 2345 6781')));
    await tester.pumpAndSettle();

    expect(find.text(l10n.reviewKeyInvalid), findsNothing);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.last!.accessKey, validKey);
  });

  testWidgets('an invalid access key shows the banner', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.pumpWidget(_harness(db, _FakeReceiptRepository(), keyArgs(invalidKey)));
    await tester.pumpAndSettle();

    expect(find.text(l10n.reviewKeyInvalid), findsOneWidget);
    expect(find.text(l10n.reviewKeyFix), findsOneWidget);
    expect(find.text(l10n.reviewKeyScan), findsOneWidget);
  });

  testWidgets('saving with an invalid key saves without a fiscal key after '
      'confirmation', (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.pumpWidget(_harness(db, repo, keyArgs(invalidKey)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    // The confirmation offers to save without a fiscal key.
    expect(find.text(l10n.reviewKeySaveWithout), findsOneWidget);
    await tester.tap(find.text(l10n.reviewKeySaveWithout));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.last!.accessKey, isNull);
  });

  testWidgets('cancelling the save-without-key confirmation does not save',
      (tester) async {
    final repo = _FakeReceiptRepository();
    await tester.pumpWidget(_harness(db, repo, keyArgs(invalidKey)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(repo.calls, 0);
  });

  testWidgets('correcting the key by hand clears the banner and saves the key',
      (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.pumpWidget(_harness(db, repo, keyArgs(invalidKey)));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.reviewKeyFix));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      validKey,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, l10n.saveButton),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(l10n.reviewKeyInvalid), findsNothing);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
    expect(repo.last!.accessKey, validKey);
  });

  testWidgets('warns when a corrected key is already stored (T-28)',
      (tester) async {
    final repo = _FakeReceiptRepository()..existing.add(validKey);
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.pumpWidget(_harness(db, repo, keyArgs(invalidKey)));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.reviewKeyFix));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      validKey,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, l10n.saveButton),
      ),
    );
    await tester.pumpAndSettle();

    // The "already saved" warning is shown.
    expect(find.text(l10n.reviewDuplicate), findsOneWidget);
  });

  // ── Possible duplicate without fiscal key (T-28, Inc 2) ────────────────────

  Future<void> seedMatchingReceipt() async {
    final clock =
        HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 11)));
    final repo = ReceiptRepositoryDrift(
        database: db, clock: clock, deviceId: 'dev', userId: 'user-1');
    await repo.save(ConfirmedReceipt(
      source: 'PHOTO',
      extractionSource: 'AI',
      merchant: 'Loja',
      issuedAt: '2026-12-11T09:20:00-03:00', // within 15 min of the new one
      totalCents: 200,
      items: [
        ReceiptItemReview(
          description: 'Arroz',
          quantity: 1,
          unit: 'UN',
          unitPriceCents: 200,
          totalPriceCents: 200,
          categoryId: 'cat1',
          categorySource: CategorySource.user,
        ),
      ],
    ));
  }

  testWidgets('warns about a possible duplicate and cancels (Revisar)',
      (tester) async {
    await seedMatchingReceipt();
    final repo = _FakeReceiptRepository();
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.pumpWidget(_harness(db, repo, photoArgs(bothCategorized)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text(l10n.dupTitle), findsOneWidget);
    await tester.tap(find.text(l10n.reviewReviewAction));
    await tester.pumpAndSettle();
    expect(repo.calls, 0);
  });

  testWidgets('warns about a possible duplicate and saves anyway',
      (tester) async {
    await seedMatchingReceipt();
    final repo = _FakeReceiptRepository();
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.pumpWidget(_harness(db, repo, photoArgs(bothCategorized)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text(l10n.dupTitle), findsOneWidget);
    await tester.tap(find.text(l10n.reviewSaveAnyway));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
  });

  group('issuedAtForEditedDay (T-22)', () {
    test('keeps the time and offset of a dated receipt', () {
      expect(
        issuedAtForEditedDay(
            '2026-12-11T09:17:46-03:00', DateTime(2026, 12, 25)),
        '2026-12-25T09:17:46-03:00',
      );
    });

    test('a date-only (midnight) stays at midnight when the day changes', () {
      expect(
        issuedAtForEditedDay(
            '2026-12-11T00:00:00-03:00', DateTime(2026, 12, 25)),
        '2026-12-25T00:00:00-03:00',
      );
    });

    test('an empty date becomes local midnight for the picked day', () {
      final result = issuedAtForEditedDay('', DateTime(2026, 12, 25));
      expect(result, startsWith('2026-12-25T00:00:00'));
      expect(() => DateTime.parse(result), returnsNormally);
    });
  });
}
