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
import 'package:monatiza/modules/reports/reports.dart'
    show CategoryTotal, categoryTotalsProvider;

CategoryTotal _cat(String id, String name, int cents) =>
    CategoryTotal(categoryId: id, categoryName: name, totalCents: cents);

Widget _harness({
  required DateTime Function() clock,
  List<CategoryTotal> totals = const [],
  FThemeData? theme,
  double textScale = 1.0,
  Size size = const Size(400, 900),
}) {
  return ProviderScope(
    overrides: [
      homeClockProvider.overrideWithValue(clock),
      categoryTotalsProvider.overrideWith((ref, range) => Stream.value(totals)),
      aiAvailabilityProvider.overrideWith(
        (ref) async =>
            const AiAvailability(mode: AiMode.enabled, quota: AiQuota(used: 0)),
      ),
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
        child: FTheme(data: theme ?? AppTheme.light, child: child!),
      ),
      home: const HomeScreen(),
    ),
  );
}

Future<AppLocalizations> _l10n() =>
    AppLocalizations.delegate.load(const Locale('pt'));

void main() {
  testWidgets('shows the monkey, the month total and the actions', (t) async {
    await t.pumpWidget(_harness(
      clock: () => DateTime(2026, 12, 15),
      totals: [_cat('a', 'Comida', 7728), _cat('b', 'Limpeza', 4299)],
    ));
    await t.pump();
    final l10n = await _l10n();

    // Monkey in place of the word "Monatiza".
    expect(find.bySemanticsLabel('Monatiza'), findsOneWidget);
    expect(find.text('Monatiza'), findsNothing);

    // "Gasto em dezembro" and the sum of the category totals.
    expect(find.text(l10n.homeSpentInMonth(l10n.monthName('12'))),
        findsOneWidget);
    expect(find.text(Money.formatBrl(12027)), findsOneWidget);

    // The three actions.
    expect(find.text(l10n.scanReceiptButton), findsOneWidget);
    expect(find.text(l10n.photoReceiptButton), findsOneWidget);
    expect(find.text(l10n.newExpenseButton), findsOneWidget);

    // AI quota indicator.
    expect(find.text(l10n.aiQuotaLabel(0, 500)), findsOneWidget);
  });

  testWidgets('with no spending the total is R\$ 0,00', (t) async {
    await t.pumpWidget(_harness(clock: () => DateTime(2026, 12, 15)));
    await t.pump();
    expect(find.text(Money.formatBrl(0)), findsOneWidget);
  });

  testWidgets('the month updates when the app returns to the foreground', (t) async {
    var now = DateTime(2026, 12, 31, 23, 59);
    await t.pumpWidget(_harness(clock: () => now));
    await t.pump();
    final l10n = await _l10n();

    expect(find.text(l10n.homeSpentInMonth(l10n.monthName('12'))),
        findsOneWidget); // dezembro

    // The session stays open across midnight into January.
    now = DateTime(2027, 1, 1, 0, 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();

    expect(find.text(l10n.homeSpentInMonth(l10n.monthName('1'))),
        findsOneWidget); // janeiro
    expect(find.text(l10n.homeSpentInMonth(l10n.monthName('12'))), findsNothing);
  });

  testWidgets('nothing overflows at 360 width with 130% text (light)', (t) async {
    await t.pumpWidget(_harness(
      clock: () => DateTime(2026, 12, 15),
      totals: [_cat('a', 'Supermercado', 123456)],
      size: const Size(360, 900),
      textScale: 1.3,
    ));
    await t.pump();
    expect(t.takeException(), isNull);
  });

  testWidgets('nothing overflows at 360 width with 130% text (dark)', (t) async {
    await t.pumpWidget(_harness(
      clock: () => DateTime(2026, 12, 15),
      totals: [_cat('a', 'Supermercado', 123456)],
      theme: AppTheme.dark,
      size: const Size(360, 900),
      textScale: 1.3,
    ));
    await t.pump();
    expect(t.takeException(), isNull);
  });
}
