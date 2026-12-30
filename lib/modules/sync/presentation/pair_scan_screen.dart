import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/sync/domain/pairing_exceptions.dart';
import 'package:monatiza/modules/sync/presentation/pairing_providers.dart';

/// Scans the other phone's pairing QR and stores the shared secret on this
/// phone (RF-10.1). On success it shows a confirmation and returns.
class PairScanScreen extends ConsumerStatefulWidget {
  const PairScanScreen({super.key});

  @override
  ConsumerState<PairScanScreen> createState() => _PairScanScreenState();
}

class _PairScanScreenState extends ConsumerState<PairScanScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _handled = false;
  AsyncValue<void>? _state;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    final raw =
        capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;

    _handled = true;
    await _controller.stop();
    setState(() => _state = const AsyncValue.loading());

    try {
      final peerId = await ref.read(pairingServiceProvider).acceptScannedQr(raw);
      // Register the peer provisionally so it shows as "Vinculado, ainda não
      // sincronizado" from the start (T-26). Idempotent; not an authentication.
      await ref.read(syncPeerStoreProvider).recordPeer(peerId);
      // Now paired: go on the air immediately so the other phone can reach us,
      // without having to reopen the app (T-26).
      unawaited(ref.read(syncPresenceProvider).start());
      ref.invalidate(isPairedProvider);
      if (!mounted) return;
      setState(() => _state = const AsyncValue.data(null));
    } on PairingFormatException catch (error, stack) {
      if (!mounted) return;
      setState(() => _state = AsyncValue.error(error, stack));
    }
  }

  Future<void> _reset() async {
    setState(() {
      _handled = false;
      _state = null;
    });
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = _state;

    return FScaffold(
      header: FHeader(title: Text(l10n.pairScanTitle)),
      child: switch (state) {
        null => MobileScanner(controller: _controller, onDetect: _onDetect),
        AsyncError() => _message(
            l10n.pairError,
            FButton(onPress: _reset, child: Text(l10n.pairTryAgain)),
          ),
        AsyncData() => _message(
            l10n.pairSuccess,
            FButton(
              onPress: () => context.pop(),
              child: Text(l10n.dialogOk),
            ),
          ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _message(String text, Widget action) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              action,
            ],
          ),
        ),
      );
}
