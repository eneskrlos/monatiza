import 'dart:ui' show Brightness;

import 'package:forui/forui.dart';

/// Application theme built on top of Forui's `neutral` palette.
///
/// The app targets touch devices (phones), so the `touch` variants are used.
/// See doc/plan.md section 3: `FTheme.neutral.light.touch` / `.dark.touch`.
abstract final class AppTheme {
  const AppTheme._();

  /// Light theme for touch devices.
  static FThemeData get light => FTheme.neutral.light.touch;

  /// Dark theme for touch devices.
  static FThemeData get dark => FTheme.neutral.dark.touch;

  /// Returns the theme matching the given system [brightness].
  static FThemeData themeFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}
