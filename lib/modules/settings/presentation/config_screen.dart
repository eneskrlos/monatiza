import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/app/brand_header.dart';
import 'package:monatiza/core/identity/identity_providers.dart';
import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/ui/brand_colors.dart';
import 'package:monatiza/modules/ai/ai.dart'
    show AiAvailability, AiMode, aiAvailabilityProvider, aiManualSwitchProvider;
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/sync/sync.dart'
    show
        PairingStatus,
        isPairedProvider,
        lastSyncAtOf,
        pairingStatusOf,
        syncPeerStoreProvider,
        syncPeersProvider;

/// Configurações (T-17 + T-20 redesign): four grouped cards — this phone, AI
/// mode, linked phones and data. Only the presentation changed in T-20; the
/// providers and actions are the same, and the pairing secret is never shown.
class ConfigScreen extends ConsumerWidget {
  const ConfigScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final name = ref.watch(currentUserNameProvider);
    final availability = ref.watch(aiAvailabilityProvider);
    final peers = ref.watch(syncPeersProvider);
    final isPaired = ref.watch(isPairedProvider);

    return FScaffold(
      childPad: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BrandHeader(title: l10n.configTitle),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                // --- Group 1: this phone ------------------------------------
                _GroupTitle(l10n.configDeviceSection),
                _Card(children: [
                  _Row(
                    icon: FLucideIcons.smartphone,
                    title: name.asData?.value ?? '…',
                    onTap: () => _editDeviceName(
                        context, ref, l10n, name.asData?.value ?? ''),
                    trailing: _TextAction(l10n.configEdit),
                  ),
                ]),
                const SizedBox(height: 20),

                // --- Group 2: AI mode ---------------------------------------
                _GroupTitle(l10n.configAiSection),
                availability.when(
                  loading: () => const _Card(children: [_Row.placeholder()]),
                  error: (_, _) => const _Card(children: [_Row.placeholder()]),
                  data: (a) => _Card(children: [
                    _QuotaRow(availability: a),
                    _Row(
                      icon: FLucideIcons.circleOff,
                      title: l10n.aiModeSwitchLabel,
                      trailing: FSwitch(
                        value: a.mode == AiMode.manualOff,
                        semanticsLabel: l10n.aiModeSwitchLabel,
                        onChange: (v) async {
                          await ref
                              .read(aiManualSwitchProvider)
                              .setNoAiForced(v);
                          ref.invalidate(aiAvailabilityProvider);
                        },
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 20),

                // --- Group 3: linked phones ---------------------------------
                _GroupTitle(l10n.configDevicesSection),
                _Card(children: [
                  peers.when(
                    loading: () => const _Row.placeholder(),
                    error: (_, _) => const _Row.placeholder(),
                    data: (list) {
                      final paired = isPaired.asData?.value;
                      if (paired == null) return const _Row.placeholder();
                      final status =
                          pairingStatusOf(isPaired: paired, peers: list);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PlainTextRow(
                              _statusText(l10n, status, lastSyncAtOf(list))),
                          // Rename is only offered once a peer has actually
                          // synced (before that its name is just its device id).
                          if (status == PairingStatus.synced)
                            for (final p
                                in list.where((p) => p.lastSyncAt != null))
                              _Row(
                                icon: FLucideIcons.smartphone,
                                title: p.name,
                                onTap: () => _editPeerName(
                                    context, ref, l10n, p.deviceId, p.name),
                                trailing: _TextAction(l10n.configRename),
                              ),
                        ],
                      );
                    },
                  ),
                  _Row(
                    icon: FLucideIcons.link,
                    title: l10n.pairButton,
                    onTap: () => context.push('/vincular-celular'),
                    trailing: const _Chevron(),
                  ),
                  _Row(
                    icon: FLucideIcons.refreshCw,
                    title: l10n.syncButton,
                    onTap: () => context.push('/sincronizar-teste'),
                  ),
                ]),
                const SizedBox(height: 20),

                // --- Group 4: data ------------------------------------------
                _GroupTitle(l10n.configDataSection),
                _Card(children: [
                  _Row(
                    icon: FLucideIcons.tags,
                    title: l10n.categoriesTitle,
                    onTap: () => context.push('/categorias'),
                    trailing: const _Chevron(),
                  ),
                  _Row(
                    icon: FLucideIcons.listChecks,
                    title: l10n.rulesTitle,
                    onTap: () => context.push('/regras'),
                    trailing: const _Chevron(),
                  ),
                  _Row(
                    icon: FLucideIcons.share2,
                    title: l10n.backupButton,
                    onTap: () => context.push('/exportar-backup'),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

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

  /// The pairing status line shown in Settings (T-26).
  String _statusText(
    AppLocalizations l10n,
    PairingStatus status,
    String? lastSyncAt,
  ) {
    switch (status) {
      case PairingStatus.notPaired:
        return l10n.configNoPeers;
      case PairingStatus.waitingForPeer:
        return l10n.configPairingWaiting;
      case PairingStatus.pairedNotSynced:
        return l10n.configPairingLinkedNotSynced;
      case PairingStatus.synced:
        final at = lastSyncAt == null ? null : DateTime.tryParse(lastSyncAt);
        if (at == null) return l10n.configPairingLinkedNotSynced;
        final date = BrDate.formatDate(at);
        final time =
            '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
        return l10n.configPairingSynced(date, time);
    }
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
    // syncPeersProvider is a stream now — it refreshes on its own (T-26).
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

// ---------------------------------------------------------------------------
// Presentation helpers (T-20).
// ---------------------------------------------------------------------------

/// Gray section title above each card.
class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: context.theme.colors.mutedForeground,
          ),
        ),
      );
}

/// A white card (border, radius 20, no shadow) holding a column of rows with a
/// thin divider between them.
class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(Divider(height: 1, thickness: 1, color: colors.border));
      }
      rows.add(children[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: rows,
      ),
    );
  }
}

/// A tappable row: soft-background icon on the left, title, and an optional
/// trailing widget (chevron, text action or switch). Minimum height 56.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.onTap,
    this.trailing,
  });

  /// A neutral, non-tappable placeholder used while an async value loads.
  const _Row.placeholder()
      : icon = FLucideIcons.loaderCircle,
        title = '…',
        onTap = null,
        trailing = null;

  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            _IconBadge(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ],
          ],
        ),
      ),
    );

    if (onTap == null) return content;
    return FTappable(
      onPress: onTap,
      semanticsLabel: title,
      child: content,
    );
  }
}

/// A row with only a line of muted text (e.g. "no linked phones yet").
class _PlainTextRow extends StatelessWidget {
  const _PlainTextRow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              style: TextStyle(
                fontSize: 16,
                color: context.theme.colors.mutedForeground,
              ),
            ),
          ),
        ),
      );
}

/// The AI-quota row: sparkles icon, "IA hoje: x de y pedidos" and the usage bar
/// below, colored by the current threshold (reuses the home-screen logic, D-71).
class _QuotaRow extends StatelessWidget {
  const _QuotaRow({required this.availability});

  final AiAvailability availability;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.theme.colors;
    final status = colors.aiStatus;
    final quota = availability.quota;
    final statusColor = quota.exhausted
        ? status.exhausted
        : quota.warning
            ? status.warning
            : status.ok;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const _IconBadge(FLucideIcons.sparkles),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.aiQuotaLabel(quota.used, quota.limit),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: quota.fraction.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: colors.muted,
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
              ),
            ),
            if (_statusText(l10n, availability.mode) case final text?)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  text,
                  style: TextStyle(color: statusColor, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String? _statusText(AppLocalizations l10n, AiMode mode) => switch (mode) {
        AiMode.manualOff => l10n.aiStatusManual,
        AiMode.quotaExhausted => l10n.aiStatusExhausted,
        AiMode.offline => l10n.aiStatusOffline,
        AiMode.enabled => null,
      };
}

/// A rounded square with the brand's soft background behind a small icon.
class _IconBadge extends StatelessWidget {
  const _IconBadge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.secondary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 20, color: colors.secondaryForeground),
    );
  }
}

/// A trailing chevron meaning "opens another screen".
class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) => Icon(
        FLucideIcons.chevronRight,
        size: 20,
        color: context.theme.colors.mutedForeground,
      );
}

/// A trailing text action (e.g. "Editar", "Renomear"), in the primary color.
class _TextAction extends StatelessWidget {
  const _TextAction(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: context.theme.colors.primary,
        ),
      );
}
