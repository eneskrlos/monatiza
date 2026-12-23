import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/ui/brand_colors.dart';

/// The brand header used by Relatórios and Configurações (T-20,
/// doc/diseno/rediseno.md §3/§6/§7): a title on the brand header background that
/// reaches behind the status bar. Colors come from the theme's [BrandColors].
class BrandHeader extends StatelessWidget {
  const BrandHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return ColoredBox(
      color: colors.brand.headerBackground,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: colors.brand.headerForeground,
            ),
          ),
        ),
      ),
    );
  }
}
