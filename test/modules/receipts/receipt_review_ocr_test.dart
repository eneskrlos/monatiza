import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiCategorizationRequest, AiCategorizationResult, AiCategorizer;
import 'package:monatiza/modules/categories/categories.dart';
import 'package:monatiza/modules/receipts/data/category_rule_lookup.dart';
import 'package:monatiza/modules/receipts/data/mlkit_receipt_reader.dart';
import 'package:monatiza/modules/receipts/data/product_catalog_lookup.dart';
import 'package:monatiza/modules/receipts/data/receipt_preparer.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart';
import 'package:monatiza/modules/receipts/domain/receipt_repository.dart';
import 'package:monatiza/modules/receipts/domain/receipt_review.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_providers.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_review_screen.dart';

import '../../support/ocr_dump.dart';

/// Screen behaviour for the no-AI OCR review (T-24): completing a missing price
/// or name, blocking save on incomplete items, total vs sum, total not read.
/// The fixtures are the anonymized tickets; the AI is never used here.

class _UnusedCategorizer implements AiCategorizer {
  @override
  Future<AiCategorizationResult> categorize(AiCategorizationRequest request) async =>
      throw StateError('no-AI path must not call the categorizer');
}

class _FakeReceiptRepository implements ReceiptRepository {
  ConfirmedReceipt? last;
  int calls = 0;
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

ReceiptDraft _draftFromFixture(String name) {
  final dump =
      File('test/modules/receipts/fixtures/$name').readAsStringSync();
  final result = const ReceiptOcrParser().parse(loadOcrDump(dump));
  // A fixed past date so the date never blocks saving in these tests.
  return MlKitReceiptReader.draftFromResult(result, now: DateTime(2026, 12, 11));
}

void main() {
  late appdb.AppDatabase db;

  setUp(() async {
    db = appdb.AppDatabase(NativeDatabase.memory());
    // Rules so the complete lines get a category (keeps the assertions on the
    // T-24 behaviour, not on the uncategorized confirmation).
    for (final kw in [
      'sab', 'marg', 'cafe', 'tomate', 'cresp', 'mamao', 'banana',
      'papel', 'iog', 'agua', 'abacat', 'tahit', 'batat', 'item',
    ]) {
      await db.into(db.categoryRules).insert(
            appdb.CategoryRulesCompanion.insert(
              id: 'r-$kw',
              updatedAt: '1',
              updatedBy: 'dev',
              keyword: kw,
              categoryId: 'cat1',
            ),
          );
    }
  });
  tearDown(() => db.close());

  final categories = <Category>[
    const Category(id: 'cat1', name: 'Comida', parentId: null, active: true),
    const Category(
        id: reservedCategoryId,
        name: 'Sem categoria',
        parentId: null,
        active: true),
  ];
  final leaves = categories.where((c) => c.id != reservedCategoryId).toList();

  Widget harness(
    _FakeReceiptRepository repo,
    ReceiptReviewArgs args, {
    bool dark = false,
    double textScale = 1.0,
  }) {
    final router = GoRouter(
      initialLocation: '/review',
      routes: [
        GoRoute(path: '/', builder: (c, s) => const SizedBox()),
        GoRoute(
            path: '/review',
            builder: (c, s) => ReceiptReviewScreen(args: args)),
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: FTheme(
            data: dark ? FTheme.neutral.dark.touch : FTheme.neutral.light.touch,
            child: child!,
          ),
        ),
      ),
    );
  }

  ReceiptReviewArgs ocrArgs(ReceiptDraft draft) => ReceiptReviewArgs(
        draft: draft,
        source: 'PHOTO',
        extractionSource: 'APP_OCR',
        useAi: false,
      );

  Future<AppLocalizations> pump(
    WidgetTester tester,
    _FakeReceiptRepository repo,
    ReceiptDraft draft,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 5000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(harness(repo, ocrArgs(draft)));
    await tester.pumpAndSettle();
    return AppLocalizations.delegate.load(const Locale('pt'));
  }

  Finder saveButton(AppLocalizations l10n) =>
      find.widgetWithText(FButton, l10n.saveButton);

  testWidgets('1A limpo: sem avisos e salva', (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n = await pump(tester, repo, _draftFromFixture('caso1_1a.txt'));

    expect(find.text(l10n.reviewNoPrice), findsNothing);
    expect(find.text(l10n.reviewNoDescription), findsNothing);
    expect(find.text(l10n.reviewBadgeReview), findsNothing);

    await tester.tap(saveButton(l10n));
    await tester.pumpAndSettle();

    expect(find.text(l10n.reviewIncompleteItems), findsNothing);
    expect(repo.calls, 1);
    expect(repo.last!.items.length, 7);
    expect(repo.last!.totalCents, 9546);
  });

  testWidgets('1B: não salva até completar mamão e banana', (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n = await pump(tester, repo, _draftFromFixture('caso1_1b.txt'));

    // The two unreadable prices show "Sem preço" (never R$ 0).
    expect(find.text(l10n.reviewNoPrice), findsNWidgets(2));

    // Saving is blocked and the message points to the incomplete items.
    await tester.tap(saveButton(l10n));
    await tester.pumpAndSettle();
    expect(find.text(l10n.reviewIncompleteItems), findsOneWidget);
    expect(repo.calls, 0);
    await tester.tap(find.text(l10n.dialogOk));
    await tester.pumpAndSettle();

    // Complete the two prices (7,06 and 7,80): sum reaches 95,46.
    Future<void> fillFirstMissing(String total) async {
      await tester.tap(find.widgetWithText(FButton, l10n.reviewInformPrice).first);
      await tester.pumpAndSettle();
      final totalField = find
          .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
          .last;
      await tester.enterText(totalField, total);
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(TextButton, l10n.saveButton),
      ));
      await tester.pumpAndSettle();
    }

    await fillFirstMissing('7,06');
    await fillFirstMissing('7,80');

    expect(find.text(l10n.reviewNoPrice), findsNothing);

    await tester.tap(saveButton(l10n));
    await tester.pumpAndSettle();

    expect(repo.calls, 1);
    expect(repo.last!.totalCents, 9546);
    expect(repo.last!.items.length, 7);
  });

  testWidgets('Caso 2 sem descrição: pede o nome e conserva o valor',
      (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n =
        await pump(tester, repo, _draftFromFixture('caso2_sem_descricao.txt'));

    // The line with no name shows "Sem descrição" and its value is kept (2,73).
    expect(find.text(l10n.reviewNoDescription), findsOneWidget);
    expect(find.textContaining('2,73'), findsWidgets);

    // Saving is blocked until the name is filled.
    await tester.tap(saveButton(l10n));
    await tester.pumpAndSettle();
    expect(find.text(l10n.reviewIncompleteItems), findsOneWidget);
    expect(repo.calls, 0);
  });

  // A complete, coded line, to exercise the T-25 additions (show the code and
  // edit the name of an otherwise-complete item).
  ReceiptDraft codedDraft() => ReceiptDraft(
        items: const [
          ReceiptItemDraft(
            code: '7891234',
            description: 'Produto',
            quantity: 1,
            unit: 'UN',
            unitPriceCents: 500,
            totalPriceCents: 500,
          ),
        ],
        totalCents: 500,
        issuedAt: '2026-12-11T09:17:46-03:00',
      );

  testWidgets('shows the product code and lets the name be edited (T-25)',
      (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n = await pump(tester, repo, codedDraft());

    // The code is shown under the name.
    expect(find.text(l10n.reviewItemCode('7891234')), findsOneWidget);

    // Editing the name of a complete item is now possible.
    await tester.tap(find.widgetWithText(FButton, l10n.reviewEditValues).first);
    await tester.pumpAndSettle();
    final nameField = find
        .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
        .first;
    await tester.enterText(nameField, 'Arroz Tipo 1');
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, l10n.saveButton),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Arroz Tipo 1'), findsOneWidget);
    expect(find.text('Produto'), findsNothing);
  });

  testWidgets('refuses to save an empty item name (T-25)', (tester) async {
    final repo = _FakeReceiptRepository();
    final l10n = await pump(tester, repo, codedDraft());

    await tester.tap(find.widgetWithText(FButton, l10n.reviewEditValues).first);
    await tester.pumpAndSettle();
    final nameField = find
        .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
        .first;
    await tester.enterText(nameField, '   ');
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, l10n.saveButton),
    ));
    await tester.pumpAndSettle();

    // The dialog stays open with the error; the name is not cleared.
    expect(find.text(l10n.reviewNameRequired), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('soma diferente do total: pede confirmação e salva',
      (tester) async {
    final repo = _FakeReceiptRepository();
    final draft = ReceiptDraft(
      items: const [
        ReceiptItemDraft(
            description: 'Item A',
            quantity: 1,
            unit: 'UN',
            unitPriceCents: 500,
            totalPriceCents: 500),
        ReceiptItemDraft(
            description: 'Item B',
            quantity: 1,
            unit: 'UN',
            unitPriceCents: 300,
            totalPriceCents: 300),
      ],
      totalCents: 900, // sum is 800: a 1,00 difference
      totalRead: true,
      issuedAt: '2026-12-11T00:00:00-03:00',
    );
    final l10n = await pump(tester, repo, draft);

    await tester.tap(saveButton(l10n));
    await tester.pumpAndSettle();

    expect(find.text(l10n.reviewMismatchTitle), findsOneWidget);
    expect(repo.calls, 0);

    await tester.tap(find.text(l10n.reviewSaveAnyway));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
    expect(repo.last!.totalCents, 900);
  });

  testWidgets('total do cupom não lido: avisa e não mostra diferença',
      (tester) async {
    final repo = _FakeReceiptRepository();
    final draft = ReceiptDraft(
      items: const [
        ReceiptItemDraft(
            description: 'Item A',
            quantity: 1,
            unit: 'UN',
            unitPriceCents: 500,
            totalPriceCents: 500),
      ],
      totalCents: 500,
      totalRead: false,
      issuedAt: '2026-12-11T00:00:00-03:00',
    );
    final l10n = await pump(tester, repo, draft);

    expect(find.text(l10n.reviewTotalNotRead), findsOneWidget);
    expect(find.textContaining(l10n.reviewDifferenceLabel), findsNothing);

    // With no read total there is no mismatch dialog: it saves directly.
    await tester.tap(saveButton(l10n));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
  });

  // Accessibility: 360 dp wide at 130% text, light and dark. The test
  // framework turns any layout overflow into a failure, so rendering the
  // richest fixture (1B: missing prices, badges, warnings) is the check.
  for (final dark in [false, true]) {
    testWidgets('renders at 360 dp / 130% text (${dark ? 'dark' : 'light'})',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 6000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(harness(
        _FakeReceiptRepository(),
        ocrArgs(_draftFromFixture('caso1_1b.txt')),
        dark: dark,
        textScale: 1.3,
      ));
      await tester.pumpAndSettle();

      final l10n = AppLocalizations.delegate.load(const Locale('pt'));
      // The screen rendered (no overflow was thrown) and shows its content.
      expect(find.text((await l10n).reviewNoPrice), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }
}
