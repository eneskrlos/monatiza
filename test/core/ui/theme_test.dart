import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/ui/theme.dart';

void main() {
  group('AppTheme', () {
    test('light theme uses light brightness', () {
      expect(AppTheme.light.colors.brightness, Brightness.light);
    });

    test('dark theme uses dark brightness', () {
      expect(AppTheme.dark.colors.brightness, Brightness.dark);
    });

    test('themeFor returns the theme matching the system brightness', () {
      expect(AppTheme.themeFor(Brightness.light).colors.brightness,
          Brightness.light);
      expect(AppTheme.themeFor(Brightness.dark).colors.brightness,
          Brightness.dark);
    });
  });
}
