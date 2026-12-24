import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/categories/categories.dart';
import 'package:monatiza/modules/manual_expenses/manual_expenses.dart';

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

Widget _harness(FakeManualExpenseRepository repo) {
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
  testWidgets('excludes the reserved category from the selector',
      (tester) async {
    await tester.pumpWidget(_harness(FakeManualExpenseRepository()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('field_category')));
    await tester.pumpAndSettle();

    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Sem categoria'), findsNothing);
  });

  testWidgets('shows validation errors and does not save an empty form',
      (tester) async {
    final repo = FakeManualExpenseRepository();
    await tester.pumpWidget(_harness(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Obrigatório'), findsWidgets);
    expect(find.text('Selecione uma categoria'), findsOneWidget);
    expect(repo.calls, 0);
  });

  testWidgets('saves a valid manual expense', (tester) async {
    final repo = FakeManualExpenseRepository();
    await tester.pumpWidget(_harness(repo));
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
}
