import 'dart:async';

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

Widget _app() => MaterialApp(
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
    );

Widget _harness(Stream<List<Category>> stream) => ProviderScope(
      overrides: [
        activeCategoriesProvider.overrideWith((ref) => stream),
      ],
      child: _app(),
    );

void main() {
  testWidgets('lists categories and offers actions for a normal one',
      (tester) async {
    await tester.pumpWidget(_harness(Stream.value([_cat('c1', 'Mercado')])));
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
      _harness(Stream.value([_cat(reservedCategoryId, 'Sem categoria')])),
    );
    await tester.pump();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text('Sem categoria'), findsOneWidget);
    expect(find.text(l10n.categoriesRename), findsNothing);
    expect(find.text(l10n.categoriesDeactivate), findsNothing);
    expect(find.text(l10n.categoriesMerge), findsNothing);
  });

  testWidgets('the list reacts to a new category without restart (T-23)',
      (tester) async {
    // The provider is reactive (a stream): a later emission must update the
    // list on its own, with no rebuild of the screen and no restart.
    final controller = StreamController<List<Category>>();
    addTearDown(controller.close);

    await tester.pumpWidget(_harness(controller.stream));

    controller.add([_cat('c1', 'Mercado')]);
    await tester.pump();
    expect(find.text('Mercado'), findsOneWidget);
    expect(find.text('Farmácia'), findsNothing);

    // A new category appears in the stream (e.g. just created): shown at once.
    controller.add([_cat('c1', 'Mercado'), _cat('c2', 'Farmácia')]);
    await tester.pump();
    expect(find.text('Farmácia'), findsOneWidget);
  });
}
