import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/database/app_database.dart' as appdb;
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/sync/hlc.dart';
import 'package:monatiza/core/sync/hlc_clock.dart';
import 'package:monatiza/modules/categories/categories.dart'
    show
        Category,
        activeCategoriesProvider,
        categoryRepositoryProvider,
        reservedCategoryId;
import 'package:monatiza/modules/categories/data/category_repository_drift.dart';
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

Widget _harness(List<Category> categories) => ProviderScope(
      overrides: [
        activeCategoriesProvider
            .overrideWith((ref) => Stream.value(categories)),
      ],
      child: _app(),
    );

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

  testWidgets('a newly created category appears without restart (T-23)',
      (tester) async {
    // Backed by a real in-memory database so the reactive stream drives the
    // list: creating a category must show it with no manual refresh.
    final db = appdb.AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final clock =
        HlcClock(Hlc.initial('dev', wallTime: DateTime.utc(2026, 12, 23)));
    final repo =
        CategoryRepositoryDrift(database: db, clock: clock, deviceId: 'dev');

    await tester.pumpWidget(ProviderScope(
      overrides: [
        categoryRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: _app(),
    ));
    await tester.pumpAndSettle();

    final l10n = await AppLocalizations.delegate.load(const Locale('pt'));
    expect(find.text('Padaria Nova'), findsNothing);

    // Open the create dialog (the screen's FButton), type a name, confirm.
    await tester.tap(find.widgetWithText(FButton, l10n.categoriesCreate));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Padaria Nova');
    await tester.tap(find.widgetWithText(TextButton, l10n.categoriesCreate));
    await tester.pumpAndSettle();

    // No reopening / restart: the reactive list now shows it.
    expect(find.text('Padaria Nova'), findsOneWidget);
  });
}
