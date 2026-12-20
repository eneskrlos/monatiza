import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monatiza/app/app.dart';
import 'package:monatiza/modules/app_lock/app_lock.dart';

import '../support/fake_authenticator.dart';

/// Returns the brightness of the outermost [FTheme] applied by the app.
Brightness _appliedBrightness(WidgetTester tester) {
  final fTheme = tester.widgetList<FTheme>(find.byType(FTheme)).first;
  return fTheme.data.colors.brightness;
}

Widget _app() => ProviderScope(
      overrides: [
        authenticatorProvider.overrideWithValue(FakeAuthenticator()),
      ],
      child: const MonatizaApp(),
    );

void main() {
  testWidgets('boots and shows the app name once unlocked', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.text('Monatiza'), findsOneWidget);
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
