import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/brand_colors.dart';

/// Shell for the three primary views (Início, Relatórios, Configurações) with a
/// fixed bottom navigation bar (T-20, D-71, doc/diseno/rediseno.md §4).
///
/// The bar is a [StatefulNavigationShell] host: switching tab calls
/// [StatefulNavigationShell.goBranch], and each branch keeps its own state
/// (indexed stack). The bar is only rendered here, so it never appears on the
/// pushed screens (Novo gasto, scanner, photo, review, Categorias, Regras,
/// lock), which are top-level routes drawn over it.
///
/// Android back button:
/// - On the Início tab (index 0): back is allowed, so the system exits the app.
/// - On Relatórios/Configurações (index > 0): back is intercepted and returns to
///   Início (Material start-destination behavior), instead of exiting.
/// - On a pushed screen: that screen is on top, so back pops it and returns to
///   the tab it came from (this shell is not involved).
class ScaffoldWithNavBar extends StatelessWidget {
  const ScaffoldWithNavBar({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final current = navigationShell.currentIndex;

    final destinations = <({IconData icon, String label})>[
      (icon: FLucideIcons.house, label: l10n.homeTab),
      (icon: FLucideIcons.chartColumn, label: l10n.reportsTitle),
      (icon: FLucideIcons.settings, label: l10n.configTitle),
    ];

    return PopScope(
      canPop: current == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) navigationShell.goBranch(0);
      },
      child: FScaffold(
        childPad: false,
        footer: FBottomNavigationBar(
          // Respect the system navigation/gesture bar (edge-to-edge, targetSdk
          // 36): the card background still reaches the bottom edge, but the
          // icons and labels are lifted above the system inset so the names are
          // not clipped (obs. 8). The inset is taken from the system once, via
          // SafeArea — FBottomNavigationBar sets its extra bottom padding to 0
          // when safeAreaBottom is true, so it is never double-counted.
          safeAreaBottom: true,
          index: current,
          onChange: (index) => navigationShell.goBranch(
            index,
            // Re-tapping the active tab resets it to its initial location.
            initialLocation: index == current,
          ),
          children: [
            for (var i = 0; i < destinations.length; i++)
              FBottomNavigationBarItem(
                icon: _NavIcon(
                  icon: destinations[i].icon,
                  selected: i == current,
                ),
                semanticsLabel: destinations[i].label,
                label: Text(
                  destinations[i].label,
                  style: TextStyle(
                    fontWeight:
                        i == current ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
          ],
        ),
        child: navigationShell,
      ),
    );
  }
}

/// The icon of a bottom-navigation destination. When [selected], the icon sits
/// on the brand "pill" (yellow background, aubergine icon) so the active tab is
/// not conveyed by color alone (paired with the bold label).
class _NavIcon extends StatelessWidget {
  const _NavIcon({required this.icon, required this.selected});

  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    if (!selected) {
      return Icon(icon, color: colors.mutedForeground, size: 24);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: colors.brand.navPillBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Icon(icon, color: colors.brand.navPillForeground, size: 24),
    );
  }
}
