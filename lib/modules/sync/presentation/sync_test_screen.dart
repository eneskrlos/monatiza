import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/sync/data/sync_session_service.dart';
import 'package:monatiza/modules/sync/presentation/pairing_providers.dart';

/// Temporary diagnostic for T-14: runs one discover-and-connect attempt and
/// reports whether the two phones met and authenticated on the LAN. No data is
/// exchanged (that is T-15); the real "Sincronizar agora" lives in Settings
/// (T-17).
class SyncTestScreen extends ConsumerStatefulWidget {
  const SyncTestScreen({super.key});

  @override
  ConsumerState<SyncTestScreen> createState() => _SyncTestScreenState();
}

class _SyncTestScreenState extends ConsumerState<SyncTestScreen> {
  bool _running = false;
  SyncAttempt? _result;

  Future<void> _run() async {
    setState(() {
      _running = true;
      _result = null;
    });
    final result =
        await ref.read(syncSessionServiceProvider).findAndConnect();
    if (!mounted) return;
    setState(() {
      _running = false;
      _result = result;
    });
  }

  String _message(AppLocalizations l10n, SyncAttempt result) => switch (result) {
        SyncConnected() => l10n.syncTestConnected,
        SyncNoPeerFound() => l10n.syncTestNotFound,
        SyncNotPaired() => l10n.syncTestNotPaired,
        SyncFailed() => l10n.syncTestFailed,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final result = _result;

    return FScaffold(
      header: FHeader(title: Text(l10n.syncTestTitle)),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_running) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(l10n.syncTestSearching, textAlign: TextAlign.center),
              ] else ...[
                if (result != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Text(
                      _message(l10n, result),
                      textAlign: TextAlign.center,
                    ),
                  ),
                FButton(
                  onPress: _run,
                  child: Text(l10n.syncTestStart),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
