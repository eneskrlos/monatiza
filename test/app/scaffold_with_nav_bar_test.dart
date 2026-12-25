import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/scaffold_with_nav_bar.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/theme.dart';

/// A minimal branch screen that shows a tag and, on Início, a button that pushes
/// a top-level route (to check the bar disappears over pushed screens). With
/// [long], it renders a tall scrollable list to check the last item is not
/// covered by the bottom bar.
class _Branch extends StatelessWidget {
  const _Branch(this.tag, {this.pushable = false, this.long = false});
  final String tag;
  final bool pushable;
  final bool long;

  @override
  Widget build(BuildContext context) => FScaffold(
        header: FHeader(title: Text(tag)),
        child: long
            ? ListView(
                children: [
                  for (var i = 0; i < 30; i++)
                    SizedBox(height: 56, child: Text('item-$i')),
                ],
              )
            : Center(
                child: pushable
                    ? FButton(
                        onPress: () => context.push('/pushed'),
                        child: const Text('GO'),
                      )
                    : Text('body-$tag'),
              ),
      );
}

GoRouter _router({bool longInicio = false}) => GoRouter(
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) =>
              ScaffoldWithNavBar(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/',
                builder: (c, s) =>
                    _Branch('INICIO', pushable: !longInicio, long: longInicio),
              ),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/relatorios', builder: (c, s) => const _Branch('RELATORIOS')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/configuracao', builder: (c, s) => const _Branch('CONFIG')),
            ]),
          ],
        ),
        GoRoute(path: '/pushed', builder: (c, s) => const _Branch('PUSHED')),
      ],
    );

Widget _app(
  GoRouter router, {
  double bottomInset = 0,
  double textScale = 1.0,
  bool dark = false,
}) =>
    MaterialApp.router(
      routerConfig: router,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        // Simulate the Android system navigation/gesture bar inset and the
        // system font scale.
        return MediaQuery(
          data: mq.copyWith(
            padding: mq.padding.copyWith(bottom: bottomInset),
            viewPadding: mq.viewPadding.copyWith(bottom: bottomInset),
            textScaler: TextScaler.linear(textScale),
          ),
          child: FTheme(
            data: dark ? AppTheme.dark : AppTheme.light,
            child: child!,
          ),
        );
      },
    );

void main() {
  testWidgets('shows the three destinations and starts on Início', (t) async {
    await t.pumpWidget(_app(_router()));
    await t.pumpAndSettle();

    expect(find.text('INICIO'), findsOneWidget);
    // Bottom bar labels.
    expect(find.text('Início'), findsOneWidget);
    expect(find.text('Relatórios'), findsOneWidget);
    expect(find.text('Configurações'), findsOneWidget);
  });

  testWidgets('tapping a destination switches the view', (t) async {
    await t.pumpWidget(_app(_router()));
    await t.pumpAndSettle();

    await t.tap(find.text('Relatórios'));
    await t.pumpAndSettle();
    expect(find.text('RELATORIOS'), findsOneWidget);

    await t.tap(find.text('Configurações'));
    await t.pumpAndSettle();
    expect(find.text('CONFIG'), findsOneWidget);
  });

  testWidgets('the bar is not shown on a pushed screen', (t) async {
    await t.pumpWidget(_app(_router()));
    await t.pumpAndSettle();

    await t.tap(find.text('GO'));
    await t.pumpAndSettle();

    expect(find.text('PUSHED'), findsOneWidget);
    // The pushed screen is a top-level route, not wrapped by the nav scaffold,
    // so the bottom bar does not belong to it.
    expect(
      find.ancestor(
        of: find.text('PUSHED'),
        matching: find.byType(ScaffoldWithNavBar),
      ),
      findsNothing,
    );
  });

  testWidgets('Android back from another tab returns to Início', (t) async {
    await t.pumpWidget(_app(_router()));
    await t.pumpAndSettle();

    await t.tap(find.text('Relatórios'));
    await t.pumpAndSettle();
    expect(find.text('RELATORIOS'), findsOneWidget);

    // Simulate the Android back button.
    final handled = await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    expect(handled, isTrue); // the app handled back (did not exit)
    expect(find.text('INICIO'), findsOneWidget);
  });

  // Obs. 8 (folded into T-20): the bottom bar must respect the system
  // navigation/gesture bar inset (edge-to-edge), with no fixed margin, so the
  // labels are never clipped — at 360 px wide and 130 % system font, in light
  // and dark, for no inset, a small one (gestures) and a large one (3 buttons).
  group('bottom bar respects the system inset (edge-to-edge, obs. 8)', () {
    for (final inset in const [0.0, 24.0, 48.0]) {
      for (final dark in const [false, true]) {
        testWidgets(
            'inset=$inset dark=$dark keeps labels above the system bar',
            (t) async {
          t.view.devicePixelRatio = 1.0;
          t.view.physicalSize = const Size(360, 800);
          addTearDown(t.view.reset);

          await t.pumpWidget(_app(
            _router(),
            bottomInset: inset,
            textScale: 1.3,
            dark: dark,
          ));
          await t.pumpAndSettle();

          // The three labels render (nothing is clipped away).
          const labels = ['Início', 'Relatórios', 'Configurações'];
          for (final label in labels) {
            expect(find.text(label), findsOneWidget);
          }

          // Option 1: the bar's card background reaches the bottom edge.
          expect(
            t.getRect(find.byType(FBottomNavigationBar)).bottom,
            closeTo(800, 0.5),
          );

          // The labels sit above the system inset region, i.e. are not covered
          // by the Android navigation/gesture bar.
          for (final label in labels) {
            expect(
              t.getRect(find.text(label)).bottom,
              lessThanOrEqualTo(800 - inset + 0.5),
              reason: '"$label" must clear the $inset px system bar',
            );
          }
        });
      }
    }
  });

  testWidgets('the last list item is not covered by the bar (large inset)',
      (t) async {
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = const Size(360, 800);
    addTearDown(t.view.reset);

    await t.pumpWidget(_app(
      _router(longInicio: true),
      bottomInset: 48,
      textScale: 1.3,
    ));
    await t.pumpAndSettle();

    // Scroll to the end of the list.
    await t.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await t.pumpAndSettle();

    final barTop = t.getRect(find.byType(FBottomNavigationBar)).top;
    expect(
      t.getRect(find.text('item-29')).bottom,
      lessThanOrEqualTo(barTop + 0.5),
      reason: 'the last list item must stay above the bottom bar',
    );
  });
}
