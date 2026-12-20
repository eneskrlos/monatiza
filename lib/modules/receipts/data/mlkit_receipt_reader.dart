import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/receipts/data/mlkit_receipt_text_parser.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';

/// Reads a receipt photo on-device with ML Kit (no-AI mode, RF-05.6). Runs the
/// Latin text recognizer and turns the raw text into a best-effort draft with
/// [MlKitReceiptTextParser] (option (b), D-60). The thin recognizer call is
/// verified on device; the text→items parsing is unit-tested on its own.
class MlKitReceiptReader {
  MlKitReceiptReader({MlKitReceiptTextParser? parser})
      : _parser = parser ?? const MlKitReceiptTextParser();

  final MlKitReceiptTextParser _parser;

  /// Reads the image at [filePath] and returns a draft (no categories yet; the
  /// user reviews and completes it). Total defaults to the sum of the parsed
  /// lines and the date to today, since OCR does not read them reliably.
  Future<ReceiptDraft> readFromFile(String filePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final String text;
    try {
      final recognized =
          await recognizer.processImage(InputImage.fromFilePath(filePath));
      text = recognized.text;
    } on Object catch (error) {
      throw ReceiptImageException('OCR failed: $error');
    } finally {
      await recognizer.close();
    }

    final items = _parser.parse(text);
    final total = items.fold<int>(0, (acc, item) => acc + item.totalPriceCents);

    return ReceiptDraft(
      items: items,
      totalCents: total,
      issuedAt: BrDate.isoLocalMidnight(DateTime.now()),
    );
  }
}
