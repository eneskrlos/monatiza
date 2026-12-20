import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';
import 'package:monatiza/core/money/money.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/presentation/receipt_providers.dart';

/// Scans an NFC-e QR code, reads the SEFAZ page and shows the parsed draft
/// (RF-01). Confirming and saving the receipt is the review screen (T-10); this
/// screen only displays what was read.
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
  AsyncValue<ReceiptDraft>? _result;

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
    setState(() => _result = const AsyncValue.loading());

    try {
      final draft = await ref.read(receiptQrReaderProvider).read(raw);
      if (!mounted) return;
      setState(() => _result = AsyncValue.data(draft));
    } on ReceiptReadException catch (error, stack) {
      if (!mounted) return;
      setState(() => _result = AsyncValue.error(error, stack));
    }
  }

  Future<void> _reset() async {
    setState(() {
      _handled = false;
      _result = null;
    });
    await _controller.start();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final result = _result;

    return FScaffold(
      header: FHeader(title: Text(l10n.scanReceiptTitle)),
      child: switch (result) {
        null => MobileScanner(controller: _controller, onDetect: _onDetect),
        AsyncData(:final value) => _draftView(l10n, value),
        AsyncError() => _errorView(l10n),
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

  Widget _errorView(AppLocalizations l10n) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.scanError, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FButton(onPress: _reset, child: Text(l10n.scanTryAgain)),
            ],
          ),
        ),
      );

  Widget _draftView(AppLocalizations l10n, ReceiptDraft draft) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (draft.merchant != null)
          Text(draft.merchant!, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        for (final item in draft.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(item.description)),
                Text(Money.formatBrl(item.totalPriceCents)),
              ],
            ),
          ),
        const Divider(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.receiptTotalLabel,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(Money.formatBrl(draft.totalCents),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 16),
        Text(l10n.scanReviewPending),
      ],
    );
  }
}
