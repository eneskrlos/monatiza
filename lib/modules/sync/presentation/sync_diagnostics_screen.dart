import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/sync/data/sync_diagnostics.dart';
import 'package:monatiza/modules/sync/presentation/pairing_providers.dart';

/// Temporary T-26 diagnosis screen: runs the LAN sync one stage at a time and
/// shows pending / ok / error with the time and a short reason, so the cause of
/// a failure is visible on the real phones. It never shows or copies secrets,
/// keys, the QR content or expense data (only IPs, host:port, row counts and
/// error reasons). Kept as a troubleshooting tool after T-26.
class SyncDiagnosticsScreen extends ConsumerStatefulWidget {
  const SyncDiagnosticsScreen({super.key});

  @override
  ConsumerState<SyncDiagnosticsScreen> createState() =>
      _SyncDiagnosticsScreenState();
}

class _SyncDiagnosticsScreenState extends ConsumerState<SyncDiagnosticsScreen> {
  List<DiagStep> _steps = const [];
  bool _running = false;
  bool _copied = false;
  bool _busy = false;

  Future<void> _run() async {
    // Share the single sync lock: a diagnosis must not overlap a manual or
    // automatic sync (they touch the same server and database) — T-26.
    final runner = ref.read(syncRunnerProvider);
    if (!runner.tryAcquire()) {
      setState(() => _busy = true);
      return;
    }
    setState(() {
      _running = true;
      _copied = false;
      _busy = false;
      _steps = const [];
    });
    try {
      final diagnostics = await ref.read(syncDiagnosticsProvider.future);
      await for (final steps in diagnostics.run()) {
        if (!mounted) return;
        setState(() => _steps = steps);
      }
    } finally {
      runner.release();
    }
    if (!mounted) return;
    setState(() => _running = false);
  }

  Future<void> _copy(AppLocalizations l10n) async {
    final buffer = StringBuffer('${l10n.syncDiagTitle}\n');
    for (final step in _steps) {
      final at = step.at;
      final time = at == null
          ? ''
          : ' [${at.hour.toString().padLeft(2, '0')}:'
              '${at.minute.toString().padLeft(2, '0')}:'
              '${at.second.toString().padLeft(2, '0')}]';
      final detail = step.detail == null ? '' : ' — ${step.detail}';
      buffer.writeln(
          '- ${_stageLabel(l10n, step.stage)}: ${_statusLabel(l10n, step.status)}$detail$time');
    }
    await Clipboard.setData(ClipboardData(text: buffer.toString()));
    if (!mounted) return;
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return FScaffold(
      header: FHeader(title: Text(l10n.syncDiagTitle)),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(l10n.syncDiagHint, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          for (final step in _steps) _StepRow(l10n, step),
          if (_steps.isNotEmpty) const SizedBox(height: 16),
          FButton(
            onPress: _running ? null : _run,
            child: Text(l10n.syncDiagRun),
          ),
          if (_steps.isNotEmpty && !_running) ...[
            const SizedBox(height: 12),
            FButton(
              onPress: () => _copy(l10n),
              child: Text(l10n.syncDiagCopy),
            ),
          ],
          if (_copied) ...[
            const SizedBox(height: 12),
            Text(l10n.syncDiagCopied, textAlign: TextAlign.center),
          ],
          if (_busy) ...[
            const SizedBox(height: 12),
            Text(l10n.syncDiagBusy, textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }

  String _stageLabel(AppLocalizations l10n, DiagStage stage) => switch (stage) {
        DiagStage.localNetwork => l10n.syncDiagLocalNetwork,
        DiagStage.advertise => l10n.syncDiagAdvertise,
        DiagStage.discovery => l10n.syncDiagDiscovery,
        DiagStage.resolution => l10n.syncDiagResolution,
        DiagStage.tcp => l10n.syncDiagTcp,
        DiagStage.handshake => l10n.syncDiagHandshake,
        DiagStage.exchange => l10n.syncDiagExchange,
      };

  String _statusLabel(AppLocalizations l10n, DiagStatus status) =>
      switch (status) {
        DiagStatus.pending => l10n.syncDiagPending,
        DiagStatus.running => l10n.syncDiagRunning,
        DiagStatus.ok => l10n.syncDiagOk,
        DiagStatus.error => l10n.syncDiagError,
      };
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.l10n, this.step);

  final AppLocalizations l10n;
  final DiagStep step;

  @override
  Widget build(BuildContext context) {
    final symbol = switch (step.status) {
      DiagStatus.pending => '•',
      DiagStatus.running => '…',
      DiagStatus.ok => '✓',
      DiagStatus.error => '✕',
    };
    final label = switch (step.stage) {
      DiagStage.localNetwork => l10n.syncDiagLocalNetwork,
      DiagStage.advertise => l10n.syncDiagAdvertise,
      DiagStage.discovery => l10n.syncDiagDiscovery,
      DiagStage.resolution => l10n.syncDiagResolution,
      DiagStage.tcp => l10n.syncDiagTcp,
      DiagStage.handshake => l10n.syncDiagHandshake,
      DiagStage.exchange => l10n.syncDiagExchange,
    };
    final status = switch (step.status) {
      DiagStatus.pending => l10n.syncDiagPending,
      DiagStatus.running => l10n.syncDiagRunning,
      DiagStatus.ok => l10n.syncDiagOk,
      DiagStatus.error => l10n.syncDiagError,
    };
    final detail = step.detail == null ? '' : ' — ${step.detail}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 20, child: Text(symbol)),
          Expanded(child: Text('$label: $status$detail')),
        ],
      ),
    );
  }
}
