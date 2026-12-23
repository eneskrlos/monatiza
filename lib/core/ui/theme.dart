import 'package:material_ui/material_ui.dart' show Brightness, Color;
import 'package:forui/forui.dart';

import 'package:monatiza/core/ui/brand_colors.dart';

/// Application theme (T-20, D-71): Monatiza's brand palette built on top of
/// Forui's `neutral` touch theme. Colors come from the brand icon (banana
/// `#FFC72C`, aubergine `#3A1A5E`) with neutral tones derived from the
/// aubergine; see doc/diseno/rediseno.md §2.
///
/// Every screen color must come from the theme (criterion 6). Brand colors that
/// are not fields of [FColors] (header, bottom-nav pill, monkey circle, switch
/// off) live in [BrandColors]; the AI-status colors in [AiStatusColors]; the
/// chart series palette in [ChartSeriesColors].
abstract final class AppTheme {
  const AppTheme._();

  // --- Light palette (doc/diseno/rediseno.md §2) --------------------------
  static const _lightBackground = Color(0xFFFAF7FC);
  static const _lightForeground = Color(0xFF1F0F33);
  static const _lightPrimary = Color(0xFF3A1A5E);
  static const _lightPrimaryForeground = Color(0xFFFFFFFF);
  static const _lightSecondary = Color(0xFFF1EBF7);
  static const _lightSecondaryForeground = Color(0xFF3A1A5E);
  static const _lightMuted = Color(0xFFE4DBEE);
  static const _lightMutedForeground = Color(0xFF6B5B7E);
  static const _lightCard = Color(0xFFFFFFFF);
  static const _lightBorder = Color(0xFFE4DBEE);

  // --- Dark palette -------------------------------------------------------
  static const _darkBackground = Color(0xFF1A0D2B);
  static const _darkForeground = Color(0xFFF5EFFA);
  static const _darkPrimary = Color(0xFFFFC72C);
  static const _darkPrimaryForeground = Color(0xFF3A1A5E);
  static const _darkSecondary = Color(0xFF3A2557);
  static const _darkSecondaryForeground = Color(0xFFFFC72C);
  static const _darkMuted = Color(0xFF3E2A57);
  static const _darkMutedForeground = Color(0xFFB9A9CC);
  static const _darkCard = Color(0xFF281640);
  static const _darkBorder = Color(0xFF3E2A57);

  // --- Brand colors (outside FColors) ------------------------------------
  static const _banana = Color(0xFFFFC72C);
  static const _aubergine = Color(0xFF3A1A5E);

  static const _brandLight = BrandColors(
    headerBackground: _banana,
    headerForeground: _aubergine,
    navPillBackground: _banana,
    navPillForeground: _aubergine,
    monkeyCircle: _banana,
    switchOff: Color(0xFF8A7A9C),
  );

  static const _brandDark = BrandColors(
    headerBackground: Color(0xFF281640),
    headerForeground: Color(0xFFF5EFFA),
    navPillBackground: _banana,
    navPillForeground: _aubergine,
    monkeyCircle: _banana,
    switchOff: Color(0xFF9A88B0),
  );

  // AI-status colors (ok / warning / exhausted). Same values in both modes;
  // the thresholds and warning text are unchanged (answer 1, D-71).
  static const _aiStatus = AiStatusColors(
    ok: Color(0xFF16A34A),
    warning: Color(0xFFF59E0B),
    exhausted: Color(0xFFD32F2F),
  );

  // Categorical palette for the Evolução chart. #3 and #5 were adjusted to keep
  // at least 3:1 contrast against the card in both light and dark (answer 2,
  // D-71): #F59E0B → #C2740A (amber on light was 2.15) and #7C3AED → #8B5CF6
  // (violet on dark was 2.88). The other six are unchanged.
  static const _chartSeries = ChartSeriesColors(
    palette: [
      Color(0xFF2563EB),
      Color(0xFF16A34A),
      Color(0xFFC2740A),
      Color(0xFFDC2626),
      Color(0xFF8B5CF6),
      Color(0xFF0891B2),
      Color(0xFFDB2777),
      Color(0xFF65A30D),
    ],
  );

  /// Light theme for touch devices.
  static FThemeData get light {
    final base = FTheme.neutral.light.touch;
    return FThemeData(
      colors: base.colors.copyWith(
        background: _lightBackground,
        foreground: _lightForeground,
        primary: _lightPrimary,
        primaryForeground: _lightPrimaryForeground,
        secondary: _lightSecondary,
        secondaryForeground: _lightSecondaryForeground,
        muted: _lightMuted,
        mutedForeground: _lightMutedForeground,
        card: _lightCard,
        border: _lightBorder,
        extensions: const [_brandLight, _aiStatus, _chartSeries],
      ),
      touch: true,
      typography: base.typography,
      style: base.style,
    );
  }

  /// Dark theme for touch devices.
  static FThemeData get dark {
    final base = FTheme.neutral.dark.touch;
    return FThemeData(
      colors: base.colors.copyWith(
        background: _darkBackground,
        foreground: _darkForeground,
        primary: _darkPrimary,
        primaryForeground: _darkPrimaryForeground,
        secondary: _darkSecondary,
        secondaryForeground: _darkSecondaryForeground,
        muted: _darkMuted,
        mutedForeground: _darkMutedForeground,
        card: _darkCard,
        border: _darkBorder,
        extensions: const [_brandDark, _aiStatus, _chartSeries],
      ),
      touch: true,
      typography: base.typography,
      style: base.style,
    );
  }

  /// Returns the theme matching the given system [brightness].
  static FThemeData themeFor(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}
