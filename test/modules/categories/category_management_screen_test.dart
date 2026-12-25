import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/theme.dart';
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
    // The actions live behind a "⋮" menu now; the row shows the menu button.
    final menu = find.byWidgetPredicate((w) => w is PopupMenuButton);
    expect(menu, findsOneWidget);

    // Opening it reveals the three actions.
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text(l10n.categoriesRename), findsOneWidget);
    expect(find.text(l10n.categoriesDeactivate), findsOneWidget);
    expect(find.text(l10n.categoriesMerge), findsOneWidget);
  });

  testWidgets('the reserved category has no actions menu', (tester) async {
    await tester.pumpWidget(
      _harness(Stream.value([_cat(reservedCategoryId, 'Sem categoria')])),
    );
    await tester.pump();

    expect(find.text('Sem categoria'), findsOneWidget);
    // No "⋮" menu for the reserved category.
    expect(find.byWidgetPredicate((w) => w is PopupMenuButton), findsNothing);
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

  // Problem 2 (T-20 follow-up): this is a pushed screen (no bottom bar), so its
  // list must add the system navigation/gesture inset to its bottom padding, or
  // the last row ends up behind the system bar. Real finger fling to the end,
  // at 360×800, light and dark, for no inset / gestures (24) / three buttons
  // (48). The per-row actions moved into a "⋮" menu, so the rows fit at 360 px.
  // Font is at 130 % here: the "Criar categoria" label is flexible now, so it
  // wraps instead of overflowing at narrow widths (T-20, criterion 8). A
  // RenderFlex overflow would throw and fail these tests.
  Widget scrollHarness(List<Category> cats,
          {required double inset, required bool dark}) =>
      ProviderScope(
        overrides: [
          activeCategoriesProvider.overrideWith((ref) => Stream.value(cats)),
        ],
        child: MaterialApp(
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            FLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                padding: mq.padding.copyWith(bottom: inset),
                viewPadding: mq.viewPadding.copyWith(bottom: inset),
                textScaler: const TextScaler.linear(1.3),
              ),
              child: FTheme(
                data: dark ? AppTheme.dark : AppTheme.light,
                child: child!,
              ),
            );
          },
          home: const CategoryManagementScreen(),
        ),
      );

  for (final inset in const [0.0, 24.0, 48.0]) {
    for (final dark in const [false, true]) {
      testWidgets(
          'Categorias: the last row clears the system bar (inset=$inset dark=$dark)',
          (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(360, 800);
        addTearDown(tester.view.reset);

        final cats = [for (var i = 0; i < 30; i++) _cat('c$i', 'Categoria $i')];
        await tester.pumpWidget(scrollHarness(cats, inset: inset, dark: dark));
        await tester.pump();

        // Real finger flings on the Scrollable itself (it is not recycled while
        // scrolling, unlike the row widgets) until the list reaches its end.
        final scrollable = find.byType(Scrollable).first;
        await tester.fling(scrollable, const Offset(0, -8000), 8000);
        await tester.pumpAndSettle();
        await tester.fling(scrollable, const Offset(0, -8000), 8000);
        await tester.pumpAndSettle();

        // The last row is visible and sits above the system inset region.
        expect(find.text('Categoria 29'), findsOneWidget);
        expect(
          tester.getRect(find.text('Categoria 29')).bottom,
          lessThanOrEqualTo(800 - inset + 0.5),
          reason: 'the last row must clear the $inset px system bar',
        );
      });
    }
  }
}
