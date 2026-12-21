import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiAvailability, AiMode, aiAvailabilityProvider, aiManualSwitchProvider;

/// Temporary home screen.
///
/// Shows the application name, the manual-expense and receipt-reading buttons,
/// and the AI daily-quota indicator with the manual no-AI switch (RF-05, T-11).
class HomePlaceholderScreen extends ConsumerWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final availability = ref.watch(aiAvailabilityProvider);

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
            const SizedBox(height: 12),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => context.push('/relatorios'),
              child: Text(l10n.reportsButton),
            ),
            const SizedBox(height: 12),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => context.push('/vincular-celular'),
              child: Text(l10n.pairButton),
            ),
            const SizedBox(height: 12),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => context.push('/sincronizar-teste'),
              child: Text(l10n.syncButton),
            ),
            const SizedBox(height: 12),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => context.push('/exportar-backup'),
              child: Text(l10n.backupButton),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 280,
              child: availability.maybeWhen(
                data: (a) => _quotaPanel(context, ref, l10n, a),
                orElse: () => const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quotaPanel(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    AiAvailability a,
  ) {
    final quota = a.quota;
    final color = quota.exhausted
        ? const Color(0xFFD32F2F)
        : quota.warning
            ? const Color(0xFFF59E0B)
            : const Color(0xFF16A34A);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.aiQuotaLabel(quota.used, quota.limit)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: quota.fraction.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: const Color(0x22000000),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        if (_statusText(l10n, a.mode) case final status?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(status, style: TextStyle(color: color, fontSize: 12)),
          ),
        const SizedBox(height: 8),
        FSwitch(
          label: Text(l10n.aiModeSwitchLabel),
          value: a.mode == AiMode.manualOff,
          onChange: (v) async {
            await ref.read(aiManualSwitchProvider).setNoAiForced(v);
            ref.invalidate(aiAvailabilityProvider);
          },
        ),
      ],
    );
  }

  String? _statusText(AppLocalizations l10n, AiMode mode) => switch (mode) {
        AiMode.manualOff => l10n.aiStatusManual,
        AiMode.quotaExhausted => l10n.aiStatusExhausted,
        AiMode.offline => l10n.aiStatusOffline,
        AiMode.enabled => null,
      };
}
