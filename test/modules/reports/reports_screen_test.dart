import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/reports/domain/report_models.dart';
import 'package:monatiza/modules/reports/domain/reports_repository.dart';
import 'package:monatiza/modules/reports/presentation/reports_providers.dart';
import 'package:monatiza/modules/reports/presentation/reports_screen.dart';

class _FakeReportsRepository implements ReportsRepository {
  _FakeReportsRepository({
    this.categories = const [],
    this.products = const [],
  });

  final List<CategoryTotal> categories;
  final List<ProductTotal> products;

  @override
  Stream<List<CategoryTotal>> categoryTotals(DateRange range) =>
      Stream.value(categories);

  @override
  Stream<List<MonthlyCategoryTotal>> monthlyTotals({
    required String startMonth,
    required String endMonth,
  }) =>
      const Stream.empty();

  @override
  Stream<List<ProductTotal>> productTotals({
    required String categoryId,
    required DateRange range,
  }) =>
      Stream.value(products);
}

Widget _harness(ReportsRepository repo, {required bool dark}) {
  return ProviderScope(
    overrides: [reportsRepositoryProvider.overrideWithValue(repo)],
    child: MaterialApp(
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) => FTheme(
        data: dark ? FTheme.neutral.dark.touch : FTheme.neutral.light.touch,
        child: child!,
      ),
      home: const ReportsScreen(),
    ),
  );
}

void main() {
  final repoWithData = _FakeReportsRepository(
    categories: const [
      CategoryTotal(
          categoryId: 'c1', categoryName: 'Comida', totalCents: 2000),
      CategoryTotal(
          categoryId: 'c2', categoryName: 'Limpeza', totalCents: 1000),
    ],
    products: const [
      ProductTotal(description: 'Arroz', totalCents: 1500, lineCount: 2),
    ],
  );

  testWidgets('by-category view shows the chart and the period total (light)',
      (tester) async {
    await tester.pumpWidget(_harness(repoWithData, dark: false));
    await tester.pump(); // let the stream emit

    expect(find.byType(BarChart), findsOneWidget);
    // Total = 2000 + 1000 = 3000 cents = R$ 30,00.
    expect(find.textContaining('30,00'), findsWidgets);
    // The three tabs are present.
    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text(l10n.reportsTabByCategory), findsOneWidget);
    expect(find.text(l10n.reportsTabMonthly), findsOneWidget);
    expect(find.text(l10n.reportsTabDetail), findsOneWidget);
  });

  testWidgets('renders the chart in dark theme without error', (tester) async {
    await tester.pumpWidget(_harness(repoWithData, dark: true));
    await tester.pump();

    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('detail view lists the products of the chosen category',
      (tester) async {
    await tester.pumpWidget(_harness(repoWithData, dark: false));
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    await tester.tap(find.text(l10n.reportsTabDetail));
    await tester.pump(); // switch tab
    await tester.pump(); // let the detail streams emit

    // The category chooser shows the first category's name (plain text).
    expect(find.text('Comida'), findsWidgets);
    // The product line renders as plain text with its total.
    expect(find.text('Arroz'), findsOneWidget);
    expect(find.textContaining('15,00'), findsWidgets);
  });

  testWidgets('shows the empty message when there is no data', (tester) async {
    await tester.pumpWidget(_harness(_FakeReportsRepository(), dark: false));
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text(l10n.reportsEmpty), findsWidgets);
  });
}
