import 'dart:math';
import 'dart:ui' show Rect;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/receipts/domain/ocr_line.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart';

/// Reads a receipt photo on-device with ML Kit (no-AI mode, RF-05.6). Runs the
/// Latin text recognizer and feeds every recognized line — with its geometry
/// (cornerPoints) — to [ReceiptOcrParser], which de-skews the lines, groups
/// them into rows and reads ALL the products (not just the first), including
/// products split over two lines (T-24).
///
/// The thin recognizer call is verified on device; the geometry→items parsing
/// is unit-tested on its own with anonymized fixtures.
class MlKitReceiptReader {
  MlKitReceiptReader({ReceiptOcrParser? parser})
      : _parser = parser ?? const ReceiptOcrParser();

  final ReceiptOcrParser _parser;

  /// Reads the image at [filePath] and returns a draft (no categories yet; the
  /// user reviews and completes it). The total is the one printed on the ticket
  /// when it could be read, otherwise the sum of the line totals; the date
  /// defaults to today, since OCR does not read it reliably. Line values that
  /// could not be read (a missing/garbled price) come through as 0 for the user
  /// to fix on the review screen.
  Future<ReceiptDraft> readFromFile(String filePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final RecognizedText recognized;
    try {
      recognized =
          await recognizer.processImage(InputImage.fromFilePath(filePath));
    } on Object catch (error) {
      throw ReceiptImageException('OCR failed: $error');
    } finally {
      await recognizer.close();
    }

    return draftFromResult(_parser.parse(_toOcrLines(recognized)));
  }

  /// Maps a parsed OCR result to a [ReceiptDraft] (T-24). Extracted so it can be
  /// unit-tested from the fixtures without the ML Kit recognizer. The date
  /// defaults to today (OCR does not read it reliably); line values that could
  /// not be read come through flagged (priceMissing / descriptionMissing) and
  /// as 0, for the user to complete on the review screen.
  static ReceiptDraft draftFromResult(OcrParseResult result, {DateTime? now}) {
    final items = [
      for (final it in result.items)
        ReceiptItemDraft(
          code: it.code,
          description: it.description,
          quantity: it.quantity ?? 1,
          unit: it.unit,
          unitPriceCents: it.unitPriceCents ?? 0,
          totalPriceCents: it.effectiveTotalCents ?? 0,
          priceMissing: it.priceMissing,
          descriptionMissing: it.descriptionMissing,
          totalSource: it.totalSource,
          printedTotalCents: it.totalSource == TotalSource.mismatch
              ? it.printedTotalCents
              : null,
        ),
    ];

    return ReceiptDraft(
      items: items,
      totalCents: result.declaredTotalCents ?? result.sumOfTotalsCents,
      totalRead: result.declaredTotalCents != null,
      declaredItemCount: result.declaredItemCount,
      issuedAt: BrDate.isoLocalMidnight(now ?? DateTime.now()),
    );
  }

  /// Flattens ML Kit's blocks→lines into [OcrLine]s, carrying each line's four
  /// corner points (clockwise from the top-left). When a line lacks four corner
  /// points, its axis-aligned bounding box is used instead.
  static List<OcrLine> _toOcrLines(RecognizedText recognized) {
    final out = <OcrLine>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        if (line.text.trim().isEmpty) continue;
        final corners = line.cornerPoints.length == 4
            ? [
                for (final p in line.cornerPoints)
                  Point<double>(p.x.toDouble(), p.y.toDouble()),
              ]
            : _boxCorners(line.boundingBox);
        out.add(OcrLine(text: line.text, corners: corners));
      }
    }
    return out;
  }

  static List<Point<double>> _boxCorners(Rect b) => [
        Point(b.left, b.top),
        Point(b.right, b.top),
        Point(b.right, b.bottom),
        Point(b.left, b.bottom),
      ];
}
