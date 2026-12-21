import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/categories/categories.dart'
    show CategoryRuleView, categoryRulesProvider;
import 'package:monatiza/modules/categories/presentation/category_rules_screen.dart';

Widget _harness(List<CategoryRuleView> rules) {
  return ProviderScope(
    overrides: [
      categoryRulesProvider.overrideWith((ref) async => rules),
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
      home: const CategoryRulesScreen(),
    ),
  );
}

void main() {
  testWidgets('shows the explanation, the create button and the empty message',
      (tester) async {
    await tester.pumpWidget(_harness(const []));
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text(l10n.rulesExplain), findsOneWidget);
    expect(find.text(l10n.rulesCreate), findsOneWidget);
    expect(find.text(l10n.rulesEmpty), findsOneWidget);
  });

  testWidgets('lists a rule as "keyword" → category with a delete button',
      (tester) async {
    await tester.pumpWidget(
      _harness(const [
        (
          id: 'r1',
          keyword: 'leite',
          categoryId: 'c1',
          categoryName: 'Mercado',
        ),
      ]),
    );
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text('"leite" → Mercado'), findsOneWidget);
    expect(find.text(l10n.rulesDelete), findsOneWidget);
    expect(find.text(l10n.rulesEmpty), findsNothing);
  });
}
