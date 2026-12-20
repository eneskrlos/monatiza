import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';

/// Temporary home screen.
///
/// Shows the application name and, from T-06, a button to open the manual
/// expense screen. Richer screens arrive with their modules in later tasks.
class HomePlaceholderScreen extends StatelessWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FScaffold(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.appTitle),
            const SizedBox(height: 24),
            FButton(
              onPress: () => context.push('/novo-gasto'),
              child: Text(l10n.newExpenseButton),
            ),
            const SizedBox(height: 12),
            FButton(
              onPress: () => context.push('/escanear-ticket'),
              child: Text(l10n.scanReceiptButton),
            ),
            const SizedBox(height: 12),
            FButton(
              onPress: () => context.push('/foto-ticket'),
              child: Text(l10n.photoReceiptButton),
            ),
          ],
        ),
      ),
    );
  }
}
