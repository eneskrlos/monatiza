import 'dart:ui' show Brightness;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:monatiza/app/app.dart';

/// Returns the brightness of the outermost [FTheme] applied by the app.
Brightness _appliedBrightness(WidgetTester tester) {
  final fTheme = tester.widgetList<FTheme>(find.byType(FTheme)).first;
  return fTheme.data.colors.brightness;
}

void main() {
  testWidgets('boots and shows the app name', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MonatizaApp()));
    await tester.pumpAndSettle();

    expect(find.text('Monatiza'), findsOneWidget);
  });

  testWidgets('Forui theme follows the system brightness', (tester) async {
    // Dark system -> dark theme.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(const ProviderScope(child: MonatizaApp()));
    await tester.pumpAndSettle();
    expect(_appliedBrightness(tester), Brightness.dark);

    // Light system -> light theme.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(_appliedBrightness(tester), Brightness.light);
  });
}
