import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/app_lock/app_lock.dart';

import '../../support/fake_authenticator.dart';

Widget _harness(FakeAuthenticator auth) => ProviderScope(
      overrides: [authenticatorProvider.overrideWithValue(auth)],
      child: MaterialApp(
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) => FTheme(
          data: FTheme.neutral.light.touch,
          child: child!,
        ),
        home: const AppLockGate(child: Text('CONTENT')),
      ),
    );

void main() {
  const noScreenLock =
      'Configure um bloqueio de tela no dispositivo para usar o Monatiza';

  testWidgets('shows content when authentication succeeds', (tester) async {
    await tester.pumpWidget(_harness(FakeAuthenticator(unlocks: true)));
    await tester.pumpAndSettle();

    expect(find.text('CONTENT'), findsOneWidget);
    expect(find.text('Desbloquear'), findsNothing);
  });

  testWidgets('shows the lock screen when authentication fails',
      (tester) async {
    await tester.pumpWidget(_harness(FakeAuthenticator(unlocks: false)));
    await tester.pumpAndSettle();

    expect(find.text('Desbloquear'), findsOneWidget);
    expect(find.text(noScreenLock), findsNothing);
  });

  testWidgets('blocks access with a message when there is no screen lock',
      (tester) async {
    await tester.pumpWidget(_harness(FakeAuthenticator(supported: false)));
    await tester.pumpAndSettle();

    expect(find.text(noScreenLock), findsOneWidget);
    expect(find.text('Desbloquear'), findsNothing);
  });
}
