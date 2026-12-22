import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/scaffold_with_nav_bar.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/theme.dart';

/// A minimal branch screen that shows a tag and, on Início, a button that pushes
/// a top-level route (to check the bar disappears over pushed screens).
class _Branch extends StatelessWidget {
  const _Branch(this.tag, {this.pushable = false});
  final String tag;
  final bool pushable;

  @override
  Widget build(BuildContext context) => FScaffold(
        header: FHeader(title: Text(tag)),
        child: Center(
          child: pushable
              ? FButton(
                  onPress: () => context.push('/pushed'),
                  child: const Text('GO'),
                )
              : Text('body-$tag'),
        ),
      );
}

GoRouter _router() => GoRouter(
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) =>
              ScaffoldWithNavBar(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/',
                builder: (c, s) => const _Branch('INICIO', pushable: true),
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

Widget _app(GoRouter router) => MaterialApp.router(
      routerConfig: router,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        FLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) =>
          FTheme(data: AppTheme.light, child: child!),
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
}
