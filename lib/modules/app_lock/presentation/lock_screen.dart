import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/brand_colors.dart';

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
                    // The monkey replaces the word "Monatiza" (T-21). It only
                    // reads on yellow (rediseño, line 49), and the lock screen
                    // background is not yellow, so it sits inside a yellow
                    // circle in both light and dark.
                    _Monkey(colors: context.theme.colors, label: l10n.appTitle),
                    const SizedBox(height: 24),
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

/// The monkey inside a yellow circle, centered. Same treatment as the dark
/// home header and the empty state, so the monkey always reads on yellow.
class _Monkey extends StatelessWidget {
  const _Monkey({required this.colors, required this.label});

  final FColors colors;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      image: true,
      child: Container(
        width: 216,
        height: 216,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.brand.monkeyCircle,
          shape: BoxShape.circle,
        ),
        child: const Image(
          image: AssetImage('assets/images/monita.png'),
          width: 168,
        ),
      ),
    );
  }
}
