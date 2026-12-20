import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/modules/ai/ai.dart' show aiReceiptReaderProvider;
import 'package:monatiza/modules/receipts/data/image_reducer.dart';
import 'package:monatiza/modules/receipts/data/photo_receipt_reader.dart';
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

/// Reduces a receipt photo before sending it to the AI (RF-04.6).
final imageReducerProvider = Provider<ImageReducer>((ref) {
  return const ImageReducer();
});

/// Reads a receipt from a photo: reduce image + AI extraction (T-09, RF-04).
final photoReceiptReaderProvider = Provider<PhotoReceiptReader>((ref) {
  return PhotoReceiptReader(
    reducer: ref.watch(imageReducerProvider),
    aiReader: ref.watch(aiReceiptReaderProvider),
  );
});
