import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/settings/presentation/backup_providers.dart';

/// "Exportar backup" (RF-11): copies the encrypted database and opens the share
/// sheet. Its definitive home is Settings (T-17).
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

enum _Status { idle, running, done, error }

class _BackupScreenState extends ConsumerState<BackupScreen> {
  _Status _status = _Status.idle;

  Future<void> _run() async {
    setState(() => _status = _Status.running);
    try {
      final backup = await ref.read(backupExporterProvider).export();
      await ref.read(backupSharerProvider).share(backup);
      if (!mounted) return;
      setState(() => _status = _Status.done);
    } on Object {
      if (!mounted) return;
      setState(() => _status = _Status.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.theme.colors;

    return FScaffold(
      header: FHeader(title: Text(l10n.backupTitle)),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.backupExplain, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text(
                l10n.backupKeyWarning,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.mutedForeground),
              ),
              const SizedBox(height: 24),
              if (_status == _Status.running)
                const CircularProgressIndicator()
              else
                FButton(
                  onPress: _run,
                  child: Text(l10n.backupButton),
                ),
              if (_status == _Status.done || _status == _Status.error)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    _status == _Status.done
                        ? l10n.backupDone
                        : l10n.backupError,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _status == _Status.error
                          ? colors.destructive
                          : colors.foreground,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
