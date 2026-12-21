import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/identity/identity_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiMode, aiAvailabilityProvider, aiManualSwitchProvider;
import 'package:monatiza/modules/sync/sync.dart'
    show syncPeerStoreProvider, syncPeersProvider;

/// Configurações (T-17): device name, no-AI mode + quota, linked phones (with
/// editable names), and links to pairing, sync, backup and category/rule
/// management. The pairing secret is never shown (criterion).
class ConfigScreen extends ConsumerWidget {
  const ConfigScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.watch(currentUserNameProvider);
    final availability = ref.watch(aiAvailabilityProvider);
    final peers = ref.watch(syncPeersProvider);

    return FScaffold(
      header: FHeader(title: Text(l10n.configTitle)),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionTitle(context, l10n.configDeviceSection),
          Row(
            children: [
              Expanded(
                child: Text(name.asData?.value ?? '…'),
              ),
              FButton(
                variant: FButtonVariant.ghost,
                onPress: () => _editDeviceName(
                    context, ref, l10n, name.asData?.value ?? ''),
                child: Text(l10n.configEdit),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _sectionTitle(context, l10n.configAiSection),
          availability.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (a) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.aiQuotaLabel(a.quota.used, a.quota.limit)),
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
            ),
          ),
          const SizedBox(height: 24),
          _sectionTitle(context, l10n.configDevicesSection),
          peers.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (list) => Column(
              children: [
                if (list.isEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(l10n.configNoPeers),
                  )
                else
                  for (final p in list)
                    Row(
                      children: [
                        Expanded(child: Text(p.name)),
                        FButton(
                          variant: FButtonVariant.ghost,
                          onPress: () =>
                              _editPeerName(context, ref, l10n, p.deviceId, p.name),
                          child: Text(l10n.configRename),
                        ),
                      ],
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _link(context, l10n.pairButton, '/vincular-celular'),
          _link(context, l10n.syncButton, '/sincronizar-teste'),
          const SizedBox(height: 24),
          _sectionTitle(context, l10n.configDataSection),
          _link(context, l10n.categoriesTitle, '/categorias'),
          _link(context, l10n.rulesTitle, '/regras'),
          _link(context, l10n.backupButton, '/exportar-backup'),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            color: context.theme.colors.mutedForeground,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  Widget _link(BuildContext context, String label, String route) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FButton(
          variant: FButtonVariant.outline,
          onPress: () => context.push(route),
          child: Align(alignment: Alignment.centerLeft, child: Text(label)),
        ),
      );

  Future<void> _editDeviceName(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String current,
  ) async {
    final value = await _nameDialog(context, l10n, current);
    if (value == null || value.isEmpty) return;
    final service = await ref.read(currentUserServiceProvider.future);
    await service.updateName(value);
    ref.invalidate(currentUserNameProvider);
  }

  Future<void> _editPeerName(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String deviceId,
    String current,
  ) async {
    final value = await _nameDialog(context, l10n, current);
    if (value == null || value.isEmpty) return;
    await ref.read(syncPeerStoreProvider).rename(deviceId, value);
    ref.invalidate(syncPeersProvider);
  }

  Future<String?> _nameDialog(
    BuildContext context,
    AppLocalizations l10n,
    String current,
  ) async {
    final controller = TextEditingController(text: current);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.configNameDialogTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.configNameLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    return ok == true ? controller.text.trim() : null;
  }
}
