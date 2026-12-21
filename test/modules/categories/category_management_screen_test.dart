import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/categories/categories.dart'
    show Category, activeCategoriesProvider, reservedCategoryId;
import 'package:monatiza/modules/categories/presentation/category_management_screen.dart';

Category _cat(String id, String name, {String? parent}) =>
    Category(id: id, name: name, parentId: parent, active: true);

Widget _harness(List<Category> categories) {
  return ProviderScope(
    overrides: [
      activeCategoriesProvider.overrideWith((ref) async => categories),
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
      home: const CategoryManagementScreen(),
    ),
  );
}

void main() {
  testWidgets('lists categories and offers actions for a normal one',
      (tester) async {
    await tester.pumpWidget(_harness([_cat('c1', 'Mercado')]));
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text('Mercado'), findsOneWidget);
    expect(find.text(l10n.categoriesCreate), findsOneWidget);
    expect(find.text(l10n.categoriesRename), findsOneWidget);
    expect(find.text(l10n.categoriesDeactivate), findsOneWidget);
    expect(find.text(l10n.categoriesMerge), findsOneWidget);
  });

  testWidgets('the reserved category has no edit actions', (tester) async {
    await tester.pumpWidget(
      _harness([_cat(reservedCategoryId, 'Sem categoria')]),
    );
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text('Sem categoria'), findsOneWidget);
    expect(find.text(l10n.categoriesRename), findsNothing);
    expect(find.text(l10n.categoriesDeactivate), findsNothing);
    expect(find.text(l10n.categoriesMerge), findsNothing);
  });
}
