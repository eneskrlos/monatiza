import 'dart:math';

import 'package:monatiza/modules/receipts/domain/ocr_line.dart';

/// Loads an OCR dump (the anonymized fixture format, identical to the temporary
/// diagnostic button's output) into [OcrLine]s for the parser tests (T-24).
///
/// Only the per-line entries are read:
/// ```
///   L0 [l,t,r,b] c=[(x,y);(x,y);(x,y);(x,y)]  texto da linha
/// ```
/// The `[l,t,r,b]` box is ignored (the corners carry the geometry). `BLOCO`
/// headers and the leading legend line are skipped.
List<OcrLine> loadOcrDump(String dump) {
  final line = RegExp(r'^\s*L\d+\s*\[[^\]]*\]\s*c=\[([^\]]*)\]\s{1,}(.*\S)\s*$');
  final corner = RegExp(r'\(\s*(-?\d+)\s*,\s*(-?\d+)\s*\)');
  final out = <OcrLine>[];
  for (final raw in dump.split('\n')) {
    final m = line.firstMatch(raw);
    if (m == null) continue;
    final corners = <Point<double>>[
      for (final c in corner.allMatches(m.group(1)!))
        Point<double>(double.parse(c.group(1)!), double.parse(c.group(2)!)),
    ];
    if (corners.length != 4) continue;
    out.add(OcrLine(text: m.group(2)!, corners: corners));
  }
  return out;
}
