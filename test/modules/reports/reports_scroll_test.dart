import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/theme.dart';
import 'package:monatiza/modules/reports/domain/report_models.dart';
import 'package:monatiza/modules/reports/domain/reports_repository.dart';
import 'package:monatiza/modules/reports/presentation/reports_providers.dart';
import 'package:monatiza/modules/reports/presentation/reports_screen.dart';

/// A reports repository with a configurable (long) set of categories/products.
class _FakeReportsRepository implements ReportsRepository {
  _FakeReportsRepository({this.categories = const [], this.products = const []});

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

Widget _harness(ReportsRepository repo, {required bool dark}) => ProviderScope(
      overrides: [
        reportsRepositoryProvider.overrideWithValue(repo),
        reportsClockProvider.overrideWithValue(() => DateTime(2026, 12, 15)),
      ],
      child: MaterialApp(
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          FLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.3)),
          child: FTheme(data: dark ? AppTheme.dark : AppTheme.light, child: child!),
        ),
        home: const ReportsScreen(),
      ),
    );

Future<AppLocalizations> _l10n() =>
    AppLocalizations.delegate.load(const Locale('pt'));

void main() {
  // Many categories/products so the content is taller than a 360×800 screen.
  final manyCategories = [
    for (var i = 0; i < 25; i++)
      CategoryTotal(
        categoryId: 'c$i',
        categoryName: 'Categoria $i',
        totalCents: 2500 - i,
      ),
  ];
  final manyProducts = [
    for (var i = 0; i < 25; i++)
      ProductTotal(description: 'Produto $i', totalCents: 2500 - i, lineCount: 1),
  ];

  for (final dark in const [false, true]) {
    testWidgets('Relatórios > Categorias scrolls to the last category (dark=$dark)',
        (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(360, 800);
      addTearDown(t.view.reset);

      await t.pumpWidget(_harness(
        _FakeReportsRepository(categories: manyCategories),
        dark: dark,
      ));
      await t.pump(); // stream emits

      // The last category starts below the fold.
      expect(t.getRect(find.text('Categoria 24')).top, greaterThan(800));

      // A real finger fling brings it into view (the tab content now scrolls).
      await t.fling(find.text('Categoria 0'), const Offset(0, -5000), 5000);
      await t.pumpAndSettle();

      expect(find.text('Categoria 24'), findsOneWidget);
      expect(
        t.getRect(find.text('Categoria 24')).bottom,
        lessThanOrEqualTo(800.5),
        reason: 'the last category must be reachable within the viewport',
      );
    });

    testWidgets('Relatórios > Detalhe scrolls to the last product (dark=$dark)',
        (t) async {
      t.view.devicePixelRatio = 1.0;
      t.view.physicalSize = const Size(360, 800);
      addTearDown(t.view.reset);

      await t.pumpWidget(_harness(
        _FakeReportsRepository(
          categories: const [
            CategoryTotal(
                categoryId: 'c1', categoryName: 'Comida', totalCents: 9999),
          ],
          products: manyProducts,
        ),
        dark: dark,
      ));
      await t.pump();

      final l10n = await _l10n();
      await t.tap(find.text(l10n.reportsTabDetail));
      await t.pumpAndSettle(); // tab-switch animation + detail streams emit

      expect(t.getRect(find.text('Produto 24')).top, greaterThan(800));

      await t.fling(find.text('Produto 0'), const Offset(0, -5000), 5000);
      await t.pumpAndSettle();

      expect(find.text('Produto 24'), findsOneWidget);
      expect(
        t.getRect(find.text('Produto 24')).bottom,
        lessThanOrEqualTo(800.5),
        reason: 'the last product must be reachable within the viewport',
      );
    });
  }
}
