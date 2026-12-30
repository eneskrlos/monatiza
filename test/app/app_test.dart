import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monatiza/app/app.dart';
import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/modules/app_lock/app_lock.dart';
import 'package:monatiza/modules/reports/reports.dart'
    show CategoryTotal, categoryTotalsProvider;

import '../support/fake_authenticator.dart';

/// Returns the brightness of the outermost [FTheme] applied by the app.
Brightness _appliedBrightness(WidgetTester tester) {
  final fTheme = tester.widgetList<FTheme>(find.byType(FTheme)).first;
  return fTheme.data.colors.brightness;
}

Widget _app() => ProviderScope(
      overrides: [
        authenticatorProvider.overrideWithValue(FakeAuthenticator()),
        // Resolve the startup key gate so the app reaches the home (this test
        // does not exercise the locked-data screen).
        databaseKeyProvider.overrideWith((ref) async => '0' * 64),
        // The home reads the month total from a drift stream; stub it so the
        // test does not open the real (encrypted) database.
        categoryTotalsProvider
            .overrideWith((ref, range) => const Stream<List<CategoryTotal>>.empty()),
      ],
      child: const MonatizaApp(),
    );

void main() {
  testWidgets('boots and shows the home monkey once unlocked', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    // The home header shows the monkey (labelled "Monatiza") in place of the
    // word; the lock screen that would carry the text is gone once unlocked.
    expect(find.bySemanticsLabel('Monatiza'), findsOneWidget);
    expect(find.text('Monatiza'), findsNothing);
  });

  testWidgets('Forui theme follows the system brightness', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    expect(_appliedBrightness(tester), Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(_appliedBrightness(tester), Brightness.light);
  });
}
