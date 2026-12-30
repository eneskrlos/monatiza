import 'package:forui/forui.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:monatiza/core/l10n/gen/app_localizations.dart';

/// Scans an NFC-e QR and returns its raw value to the caller, WITHOUT fetching
/// the SEFAZ page (T-28). Used from the review screen to correct an access key
/// whose check digit did not validate: the caller extracts the key from the QR,
/// checks the CNPJ against the ticket and replaces only the key, keeping the
/// items and total already reviewed.
///
/// Pops with the raw QR string on the first detection, or with null if the user
/// backs out.
class QrKeyScannerScreen extends StatefulWidget {
  const QrKeyScannerScreen({super.key});

  @override
  State<QrKeyScannerScreen> createState() => _QrKeyScannerScreenState();
}

class _QrKeyScannerScreenState extends State<QrKeyScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final raw =
        capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;
    _handled = true;
    context.pop(raw);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return FScaffold(
      header: FHeader(title: Text(l10n.reviewKeyScanTitle)),
      child: MobileScanner(controller: _controller, onDetect: _onDetect),
    );
  }
}
