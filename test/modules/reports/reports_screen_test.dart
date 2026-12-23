import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/home_screen.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/core/ui/theme.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiAvailability, AiMode, AiQuota, aiAvailabilityProvider;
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

/// Wraps [ReportsScreen] with the pt_BR localizations and the brand theme
/// (which carries the `brand`/`chartSeries`/`aiStatus` extensions the redesigned
/// views read). [clock] fixes "now" so the period label is deterministic.
Widget _harness(
  ReportsRepository repo, {
  bool dark = false,
  DateTime Function() clock = _defaultClock,
  double textScale = 1.0,
  Size size = const Size(400, 900),
}) {
  return ProviderScope(
    overrides: [
      reportsRepositoryProvider.overrideWithValue(repo),
      reportsClockProvider.overrideWithValue(clock),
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
        data: MediaQuery.of(context).copyWith(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: FTheme(
          data: dark ? AppTheme.dark : AppTheme.light,
          child: child!,
        ),
      ),
      home: const ReportsScreen(),
    ),
  );
}

DateTime _defaultClock() => DateTime(2026, 12, 15);

Future<AppLocalizations> _l10n() =>
    AppLocalizations.delegate.load(const Locale('pt'));

void main() {
  final repoWithData = _FakeReportsRepository(
    categories: const [
      CategoryTotal(categoryId: 'c1', categoryName: 'Comida', totalCents: 2000),
      CategoryTotal(
          categoryId: 'c2', categoryName: 'Limpeza', totalCents: 1000),
    ],
    products: const [
      ProductTotal(description: 'Arroz', totalCents: 1500, lineCount: 2),
    ],
  );

  testWidgets('by-category view shows the period total and the category bars',
      (tester) async {
    await tester.pumpWidget(_harness(repoWithData));
    await tester.pump(); // let the stream emit

    final l10n = await _l10n();
    // "Total do período" with the sum of the categories (2000 + 1000 = 3000).
    expect(find.text(l10n.reportsPeriodTotal), findsOneWidget);
    expect(find.text(Money.formatBrl(3000)), findsOneWidget);
    // One bar per category with its own amount.
    expect(find.text('Comida'), findsOneWidget);
    expect(find.text('Limpeza'), findsOneWidget);
    expect(find.text(Money.formatBrl(2000)), findsOneWidget);
    expect(find.text(Money.formatBrl(1000)), findsOneWidget);
    // The three tabs are present.
    expect(find.text(l10n.reportsTabByCategory), findsOneWidget);
    expect(find.text(l10n.reportsTabMonthly), findsOneWidget);
    expect(find.text(l10n.reportsTabDetail), findsOneWidget);
  });

  testWidgets('by-category view renders in dark theme without error',
      (tester) async {
    await tester.pumpWidget(_harness(repoWithData, dark: true));
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text(l10n.reportsPeriodTotal), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail view lists the products of the chosen category',
      (tester) async {
    await tester.pumpWidget(_harness(repoWithData));
    await tester.pump();

    final l10n = await _l10n();
    await tester.tap(find.text(l10n.reportsTabDetail));
    await tester.pump(); // switch tab
    await tester.pump(); // let the detail streams emit

    // The category chooser shows the first category's name (plain text).
    expect(find.text('Comida'), findsWidgets);
    // The product line renders as plain text with its total.
    expect(find.text('Arroz'), findsOneWidget);
    expect(find.text(Money.formatBrl(1500)), findsWidgets);
  });

  testWidgets('the three tabs fit on one line at 360 width with 130% text',
      (tester) async {
    await tester.pumpWidget(_harness(
      repoWithData,
      size: const Size(360, 900),
      textScale: 1.3,
    ));
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text(l10n.reportsTabByCategory), findsOneWidget);
    expect(find.text(l10n.reportsTabMonthly), findsOneWidget);
    expect(find.text(l10n.reportsTabDetail), findsOneWidget);
    expect(tester.takeException(), isNull); // nothing overflows
  });

  testWidgets('the arrows write the month and year and cross into next year',
      (tester) async {
    // Clock fixed to December 2026 by the default harness clock.
    await tester.pumpWidget(_harness(repoWithData));
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text('${l10n.monthName('12')} de 2026'), findsOneWidget);
    expect(find.text('dezembro de 2026'), findsOneWidget);

    // Tap the "next period" arrow: December 2026 -> January 2027.
    await tester.tap(find.bySemanticsLabel(l10n.reportsNextPeriod).first);
    await tester.pumpAndSettle();

    expect(find.text('${l10n.monthName('1')} de 2027'), findsOneWidget);
    expect(find.text('janeiro de 2027'), findsOneWidget);
    expect(find.text('dezembro de 2026'), findsNothing);
  });

  testWidgets('an empty period shows the monkey and the Novo gasto button',
      (tester) async {
    await tester.pumpWidget(_harness(_FakeReportsRepository()));
    await tester.pump();

    final l10n = await _l10n();
    expect(find.text(l10n.reportsEmpty), findsWidgets);
    expect(find.text(l10n.newExpenseButton), findsOneWidget);
    expect(
      find.image(const AssetImage('assets/images/monita.png')),
      findsOneWidget,
    );
  });

  testWidgets(
      'the period total matches the home total for the same categories',
      (tester) async {
    // 2000 + 1000 = 3000 -> the figure both screens must show, read from the
    // SAME categoryTotalsProvider for the same month (December 2026).
    final expected = Money.formatBrl(3000);

    // One overrides list, reused across both pumps (Riverpod forbids changing
    // the number of overrides between pumps of the same test).
    final overrides = [
      reportsRepositoryProvider.overrideWithValue(_FakeReportsRepository()),
      reportsClockProvider.overrideWithValue(() => DateTime(2026, 12, 15)),
      homeClockProvider.overrideWithValue(() => DateTime(2026, 12, 15)),
      categoryTotalsProvider.overrideWith(
        (ref, range) => Stream.value(const [
          CategoryTotal(
              categoryId: 'c1', categoryName: 'Comida', totalCents: 2000),
          CategoryTotal(
              categoryId: 'c2', categoryName: 'Limpeza', totalCents: 1000),
        ]),
      ),
      aiAvailabilityProvider.overrideWith(
        (ref) async =>
            const AiAvailability(mode: AiMode.enabled, quota: AiQuota(used: 0)),
      ),
    ];

    Widget app(Widget home) => ProviderScope(
          overrides: overrides,
          child: MaterialApp(
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              FLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            builder: (context, child) =>
                FTheme(data: AppTheme.light, child: child!),
            home: home,
          ),
        );

    // Reports shows the figure as "Total do período".
    await tester.pumpWidget(app(const ReportsScreen()));
    await tester.pump();
    final l10n = await _l10n();
    expect(find.text(l10n.reportsPeriodTotal), findsOneWidget);
    expect(find.text(expected), findsOneWidget);

    // Home sums the same provider for the same month and shows the same figure.
    await tester.pumpWidget(app(const HomeScreen()));
    await tester.pump();
    expect(find.text(expected), findsOneWidget);
  });
}
