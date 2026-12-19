import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';

/// Screen shown while the app is locked.
///
/// When [unsupported] is true the device has no screen lock, so no unlock
/// button is shown — only a message asking the user to configure one.
class LockScreen extends StatelessWidget {
  const LockScreen({
    super.key,
    required this.unsupported,
    this.onUnlock,
  });

  final bool unsupported;
  final VoidCallback? onUnlock;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return FScaffold(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: unsupported
              ? Text(
                  l10n.lockNoScreenLock,
                  textAlign: TextAlign.center,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l10n.appTitle),
                    const SizedBox(height: 16),
                    FButton(
                      onPress: onUnlock,
                      child: Text(l10n.lockUnlockButton),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
