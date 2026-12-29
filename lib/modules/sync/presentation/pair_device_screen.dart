import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/sync/presentation/pairing_providers.dart';
import 'package:monatiza/modules/sync/presentation/pairing_qr_view.dart';

/// Shows this phone's pairing QR (its device id + a fresh 32-byte secret) and
/// a button to scan the other phone's code (RF-10.1). Opening the screen stores
/// the secret on this phone; scanning stores it on the other one.
class PairDeviceScreen extends ConsumerWidget {
  const PairDeviceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final qr = ref.watch(pairingQrDataProvider);
    final alreadyPaired = ref.watch(isPairedProvider).asData?.value ?? false;

    // Generating the QR stores the secret on this phone, so this phone is now
    // paired ("waiting for the other phone"): go on the air right away so the
    // other phone can find and reach us without reopening the app (T-26).
    ref.listen(pairingQrDataProvider, (previous, next) {
      if (next.hasValue) {
        unawaited(ref.read(syncPresenceProvider).start());
      }
    });

    return FScaffold(
      header: FHeader(title: Text(l10n.pairTitle)),
      child: SingleChildScrollView(
        // Pushed screen (no bottom bar): a SingleChildScrollView never adds the
        // system inset on its own, so add it once to the bottom padding to keep
        // the content clear of the navigation/gesture bar.
        padding: const EdgeInsets.all(24)
            .copyWith(bottom: 24 + MediaQuery.paddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.pairInstructions, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Center(
              child: qr.when(
                loading: () => const SizedBox(
                  width: 240,
                  height: 240,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => const SizedBox(
                  width: 240,
                  height: 240,
                  child: Center(child: Icon(Icons.error_outline)),
                ),
                data: (data) => PairingQrView(data: data),
              ),
            ),
            if (alreadyPaired) ...[
              const SizedBox(height: 16),
              Text(
                l10n.pairAlreadyPaired,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: context.theme.colors.mutedForeground,
                ),
              ),
            ],
            const SizedBox(height: 32),
            FButton(
              variant: FButtonVariant.outline,
              onPress: () => context.push('/vincular-celular/escanear'),
              child: Text(l10n.pairScanButton),
            ),
          ],
        ),
      ),
    );
  }
}
