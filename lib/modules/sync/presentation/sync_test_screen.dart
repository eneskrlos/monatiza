import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/sync/data/sync_runner.dart';
import 'package:monatiza/modules/sync/data/sync_session_service.dart';
import 'package:monatiza/modules/sync/domain/lost_category_warning.dart';
import 'package:monatiza/modules/sync/presentation/pairing_providers.dart';

/// "Sincronizar agora" (RF-10.6): runs one discover → handshake → exchange
/// attempt and reports the outcome. The definitive home for this action is
/// Settings (T-17).
class SyncTestScreen extends ConsumerStatefulWidget {
  const SyncTestScreen({super.key});

  @override
  ConsumerState<SyncTestScreen> createState() => _SyncTestScreenState();
}

class _SyncTestScreenState extends ConsumerState<SyncTestScreen> {
  bool _running = false;
  SyncRun? _result;

  Future<void> _run() async {
    setState(() {
      _running = true;
      _result = null;
    });
    final result = await ref.read(syncRunnerProvider).runManual();
    if (!mounted) return;
    setState(() {
      _running = false;
      _result = result;
    });
  }

  String _message(AppLocalizations l10n, SyncRun result) => switch (result) {
        SyncRunDone(:final attempt) => switch (attempt) {
            SyncConnected(:final pulled, :final pushed) =>
              l10n.syncDone(pulled, pushed),
            SyncNoPeerFound() => l10n.syncNotFound,
            SyncNotPaired() => l10n.syncNotPaired,
            SyncPeerOutdated() => l10n.syncOutdated,
            SyncFailed() => l10n.syncFailed,
          },
        SyncRunSkippedBusy() => l10n.syncBusy,
        SyncRunSkippedNoNetwork() => l10n.syncNotFound,
        SyncRunFailed() => l10n.syncFailed,
      };

  /// Hand-picked categories a merge could not keep (T-28, D7); empty otherwise.
  List<LostCategoryWarning> _lostCategories(SyncRun result) =>
      switch (result) {
        SyncRunDone(:final attempt) => switch (attempt) {
            SyncConnected(:final lostCategories) => lostCategories,
            _ => const [],
          },
        _ => const [],
      };

  String _lostLine(AppLocalizations l10n, LostCategoryWarning w) {
    final date = w.issuedAt.isEmpty ? '' : BrDate.formatIsoDate(w.issuedAt);
    final merchant = w.merchant;
    return (merchant == null || merchant.isEmpty)
        ? l10n.syncLostCategoryNoMerchant(w.count, date)
        : l10n.syncLostCategory(w.count, merchant, date);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final result = _result;

    return FScaffold(
      header: FHeader(title: Text(l10n.syncTitle)),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_running) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(l10n.syncRunning, textAlign: TextAlign.center),
              ] else ...[
                if (result != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Text(
                      _message(l10n, result),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  for (final warning in _lostCategories(result))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(
                        _lostLine(l10n, warning),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
                FButton(
                  onPress: _run,
                  child: Text(l10n.syncButton),
                ),
                const SizedBox(height: 12),
                FButton(
                  onPress: () => context.push('/sincronizar-diagnostico'),
                  child: Text(l10n.syncDiagTitle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
