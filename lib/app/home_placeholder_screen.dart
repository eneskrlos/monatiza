import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';

/// Temporary empty screen for T-01.
///
/// It only shows the application name centered, to prove the app boots with
/// Forui theming and pt_BR localization wired up. Real screens arrive with
/// their modules in later tasks.
class HomePlaceholderScreen extends StatelessWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FScaffold(
      child: Center(
        child: Text(l10n.appTitle),
      ),
    );
  }
}
