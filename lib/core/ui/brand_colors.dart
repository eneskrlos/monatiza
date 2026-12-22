import 'package:material_ui/material_ui.dart' show Color, ThemeExtension;
import 'package:forui/forui.dart';

/// Brand colors that are not fields of [FColors] (doc/diseno/rediseno.md §2),
/// carried as a theme extension so screens read them from the theme instead of
/// hard-coding values (criterion 6, D-71).
///
/// - Header background/foreground (the yellow bar behind the status bar).
/// - Bottom-navigation active pill (background/foreground).
/// - The yellow circle drawn behind the monkey.
/// - The off-track color of the switch.
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({
    required this.headerBackground,
    required this.headerForeground,
    required this.navPillBackground,
    required this.navPillForeground,
    required this.monkeyCircle,
    required this.switchOff,
  });

  final Color headerBackground;
  final Color headerForeground;
  final Color navPillBackground;
  final Color navPillForeground;
  final Color monkeyCircle;
  final Color switchOff;

  @override
  BrandColors copyWith({
    Color? headerBackground,
    Color? headerForeground,
    Color? navPillBackground,
    Color? navPillForeground,
    Color? monkeyCircle,
    Color? switchOff,
  }) =>
      BrandColors(
        headerBackground: headerBackground ?? this.headerBackground,
        headerForeground: headerForeground ?? this.headerForeground,
        navPillBackground: navPillBackground ?? this.navPillBackground,
        navPillForeground: navPillForeground ?? this.navPillForeground,
        monkeyCircle: monkeyCircle ?? this.monkeyCircle,
        switchOff: switchOff ?? this.switchOff,
      );

  @override
  BrandColors lerp(BrandColors? other, double t) {
    if (other is! BrandColors) return this;
    return BrandColors(
      headerBackground:
          Color.lerp(headerBackground, other.headerBackground, t)!,
      headerForeground:
          Color.lerp(headerForeground, other.headerForeground, t)!,
      navPillBackground:
          Color.lerp(navPillBackground, other.navPillBackground, t)!,
      navPillForeground:
          Color.lerp(navPillForeground, other.navPillForeground, t)!,
      monkeyCircle: Color.lerp(monkeyCircle, other.monkeyCircle, t)!,
      switchOff: Color.lerp(switchOff, other.switchOff, t)!,
    );
  }
}

/// The three AI-quota status colors (ok / warning / exhausted), moved out of the
/// home screen into the theme (answer 1, D-71). The thresholds and the warning
/// text are unchanged; only where the colors live changed.
class AiStatusColors extends ThemeExtension<AiStatusColors> {
  const AiStatusColors({
    required this.ok,
    required this.warning,
    required this.exhausted,
  });

  final Color ok;
  final Color warning;
  final Color exhausted;

  @override
  AiStatusColors copyWith({Color? ok, Color? warning, Color? exhausted}) =>
      AiStatusColors(
        ok: ok ?? this.ok,
        warning: warning ?? this.warning,
        exhausted: exhausted ?? this.exhausted,
      );

  @override
  AiStatusColors lerp(AiStatusColors? other, double t) {
    if (other is! AiStatusColors) return this;
    return AiStatusColors(
      ok: Color.lerp(ok, other.ok, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      exhausted: Color.lerp(exhausted, other.exhausted, t)!,
    );
  }
}

/// The categorical palette for the multi-series chart (Evolução), moved into the
/// theme (answer 2, D-71). Each color is checked to keep at least 3:1 contrast
/// against the card background in both light and dark.
class ChartSeriesColors extends ThemeExtension<ChartSeriesColors> {
  const ChartSeriesColors({required this.palette});

  final List<Color> palette;

  /// The color for series [i], wrapping around the palette.
  Color colorAt(int i) => palette[i % palette.length];

  @override
  ChartSeriesColors copyWith({List<Color>? palette}) =>
      ChartSeriesColors(palette: palette ?? this.palette);

  @override
  ChartSeriesColors lerp(ChartSeriesColors? other, double t) {
    if (other is! ChartSeriesColors || other.palette.length != palette.length) {
      return this;
    }
    return ChartSeriesColors(
      palette: [
        for (var i = 0; i < palette.length; i++)
          Color.lerp(palette[i], other.palette[i], t)!,
      ],
    );
  }
}

/// Convenience getters so screens read `context.theme.colors.brand`, etc.
extension BrandFColors on FColors {
  BrandColors get brand => extension<BrandColors>();
  AiStatusColors get aiStatus => extension<AiStatusColors>();
  ChartSeriesColors get chartSeries => extension<ChartSeriesColors>();
}
