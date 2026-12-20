import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/modules/receipts/data/receipt_qr_reader.dart';
import 'package:monatiza/modules/receipts/data/sefaz_http_client.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_client.dart';

/// HTTP client for the SEFAZ public page (D-23/D-47).
final sefazClientProvider = Provider<SefazClient>((ref) {
  return const SefazHttpClient();
});

/// Reads a receipt draft from an NFC-e QR URL (fetch + parse).
final receiptQrReaderProvider = Provider<ReceiptQrReader>((ref) {
  return ReceiptQrReader(client: ref.watch(sefazClientProvider));
});
