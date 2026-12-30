import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';

/// Shown at startup when the database file exists but its encryption key is
/// missing or unreadable (see `DatabaseLockedException` / D-80).
///
/// It never opens, recreates or deletes anything; it only reassures the user
/// that nothing was erased and offers to retry (which re-resolves the key).
class DatabaseLockedScreen extends StatelessWidget {
  const DatabaseLockedScreen({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return FScaffold(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.dbLockedMessage,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FButton(
                onPress: onRetry,
                child: Text(l10n.dbLockedRetry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
