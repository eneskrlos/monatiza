import 'package:flutter/services.dart' show Clipboard, ClipboardData; // TEMP T-27
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/modules/ai/ai.dart' show aiAvailabilityProvider;
import 'package:monatiza/modules/receipts/data/qr_diagnostic.dart'; // TEMP T-27
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_providers.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_review_screen.dart';

/// Scans an NFC-e QR code, reads the SEFAZ page and opens the review screen
/// with the parsed draft (RF-01 → RF-02). Review and saving happen there (T-10).
class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _handled = false;
  AsyncValue<void>? _state;

  /// TEMP T-27: cuando está activo, el próximo QR corre el diagnóstico (no lee
  /// ni navega). Quitar junto con `qr_diagnostic.dart` al cerrar T-27.
  bool _diagnose = false;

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

    // TEMP T-27: modo diagnóstico — no lee ni navega, solo muestra el informe.
    if (_diagnose) {
      final report = await const QrDiagnostic().run(raw);
      if (!mounted) return;
      await _showDiagnosticReport(report);
      await _reset();
      return;
    }

    try {
      final draft = await ref.read(receiptQrReaderProvider).read(raw);
      // QR is always read from SEFAZ; AI only proposes categories for the
      // review, so its availability just gates the text categorizer (T-11).
      final availability = await ref.read(aiAvailabilityProvider.future);
      if (!mounted) return;
      context.pushReplacement(
        '/revisar-ticket',
        extra: ReceiptReviewArgs(
          draft: draft,
          source: 'QR',
          extractionSource: 'SEFAZ',
          useAi: availability.isEnabled,
        ),
      );
    } on ReceiptReadException catch (error, stack) {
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
      header: FHeader(title: Text(l10n.scanReceiptTitle)),
      child: switch (state) {
        null => _scannerView(),
        AsyncError(:final error) => _errorView(l10n, error),
        _ => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(l10n.scanProcessing),
              ],
            ),
          ),
      },
    );
  }

  // TEMP T-27: cámara + botón para activar el modo diagnóstico. Quitar el
  // botón (y `_showDiagnosticReport`) al cerrar T-27; la cámara vuelve a ser
  // `MobileScanner(controller: _controller, onDetect: _onDetect)` directo.
  Widget _scannerView() => Stack(
        children: [
          Positioned.fill(
            child: MobileScanner(controller: _controller, onDetect: _onDetect),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: SafeArea(
              top: false,
              child: FButton(
                variant: FButtonVariant.outline,
                onPress: () => setState(() => _diagnose = !_diagnose),
                child: Text(_diagnose
                    ? 'Diagnóstico: ligado — aponte o QR'
                    : 'Diagnóstico do QR (T-27)'),
              ),
            ),
          ),
        ],
      );

  // TEMP T-27: muestra el informe de diagnóstico con un botón para copiar.
  Future<void> _showDiagnosticReport(String report) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Diagnóstico do QR (T-27)'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(child: SelectableText(report)),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: report));
                if (context.mounted) Navigator.of(context).pop();
              },
              child: const Text('Copiar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Fechar'),
            ),
          ],
        ),
      );

  Widget _errorView(AppLocalizations l10n, Object error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage(l10n, error), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FButton(onPress: _reset, child: Text(l10n.scanTryAgain)),
              const SizedBox(height: 8),
              FButton(
                variant: FButtonVariant.outline,
                onPress: () => context.pushReplacement('/foto-ticket'),
                child: Text(l10n.scanUsePhoto),
              ),
            ],
          ),
        ),
      );

  /// A distinct message per failure, so the user knows whether the QR was
  /// invalid, the state unsupported, SEFAZ unreachable, the note unavailable or
  /// the page unrecognized (T-27). Always paired with the "use photo" fallback.
  String _errorMessage(AppLocalizations l10n, Object error) => switch (error) {
        InvalidQrException() => l10n.scanErrorInvalidQr,
        UnsupportedStateException() => l10n.scanErrorUnsupportedState,
        SefazFetchException() => l10n.scanErrorNetwork,
        ReceiptUnavailableException() => l10n.scanErrorUnavailable,
        SefazParseException() => l10n.scanErrorUnrecognized,
        _ => l10n.scanError,
      };
}
