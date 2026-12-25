import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/theme.dart';
import 'package:monatiza/modules/app_lock/app_lock.dart';

import '../../support/fake_authenticator.dart';

Widget _harness(FakeAuthenticator auth, {bool dark = false}) => ProviderScope(
      overrides: [authenticatorProvider.overrideWithValue(auth)],
      child: MaterialApp(
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          FLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) => FTheme(
          data: dark ? AppTheme.dark : AppTheme.light,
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
    // No monkey and no word "Monatiza" on the unsupported message (T-21).
    expect(find.byType(Image), findsNothing);
    expect(find.text('Monatiza'), findsNothing);
  });

  // T-21: the lock screen shows the monkey (not the word "Monatiza"), in both
  // light and dark, with the accessibility label "Monatiza".
  for (final dark in const [false, true]) {
    testWidgets('shows the monkey instead of the word "Monatiza" (dark=$dark)',
        (tester) async {
      await tester
          .pumpWidget(_harness(FakeAuthenticator(unlocks: false), dark: dark));
      await tester.pumpAndSettle();

      // The monkey image is shown; the literal text "Monatiza" is not.
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Monatiza'), findsNothing);
      // Accessibility label for the image is "Monatiza".
      expect(
        find.bySemanticsLabel('Monatiza'),
        findsOneWidget,
      );
    });
  }

  // T-21: the pt_BR texts are handed to the system prompt.
  testWidgets('passes the pt_BR prompt texts to the authenticator',
      (tester) async {
    final auth = FakeAuthenticator(unlocks: false);
    await tester.pumpWidget(_harness(auth));
    await tester.pumpAndSettle();

    final msg = auth.lastMessages;
    expect(msg, isNotNull);
    expect(msg!.reason, 'Desbloqueie o Monatiza para continuar');
    expect(msg.title, 'Desbloquear');
    expect(msg.hint, 'Biometria ou bloqueio de tela');
    expect(msg.cancel, 'Cancelar');
  });
}
