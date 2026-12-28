import 'dart:math';

import 'package:monatiza/modules/receipts/domain/ocr_line.dart';

/// How a line item's total was obtained, for the review warnings (T-24).
enum TotalSource {
  /// Printed total read and consistent with quantity × unit price.
  read,

  /// Total not printed (or unreadable): computed as quantity × unit price.
  calculated,

  /// Printed total present but inconsistent with quantity × unit price; the
  /// computed value is proposed and the line is flagged to review.
  mismatch,

  /// No usable price, so no total could be established.
  missing,
}

/// One product parsed from the OCR (T-24). Fields may be absent/flagged; the
/// user completes them on the review screen. Nothing here is invented: a value
/// that could not be read stays null and is flagged.
class OcrParsedItem {
  OcrParsedItem({
    required this.description,
    required this.unit,
    required this.quantity,
    required this.unitPriceCents,
    required this.printedTotalCents,
    required this.effectiveTotalCents,
    required this.totalSource,
    required this.descriptionMissing,
    required this.priceMissing,
    required this.needsReview,
    this.code,
  });

  final String description;

  /// UN | KG | L | OTHER.
  final String unit;

  /// Quantity; null when it could not be read.
  final double? quantity;

  /// Unit price in cents; null when missing/incomplete (e.g. a weighed price
  /// with no decimals, or a single-decimal price like `5.4`).
  final int? unitPriceCents;

  /// Total as printed, in cents; null when not printed/unreadable.
  final int? printedTotalCents;

  /// Total to use (printed when consistent, else computed); null when it could
  /// not be established.
  final int? effectiveTotalCents;

  final TotalSource totalSource;

  /// The product code (barcode), when present; may be garbled. Never used to
  /// auto-categorize when the line [needsReview] (dubious read).
  final String? code;

  /// No description was read for this line (value-only row).
  final bool descriptionMissing;

  /// No usable price was read: the user must fill it in.
  final bool priceMissing;

  /// The line should be reviewed (total mismatch, missing data, or a line that
  /// could not be fully understood). Never dropped silently.
  final bool needsReview;

  bool get isWeighed => unit == 'KG' || unit == 'L';
}

/// Result of parsing a receipt photo's OCR (T-24).
class OcrParseResult {
  OcrParseResult({
    required this.items,
    required this.declaredTotalCents,
    required this.declaredItemCount,
    required this.qrDetected,
    required this.skewSlope,
    required this.headerFound,
  });

  final List<OcrParsedItem> items;

  /// "VALOR TOTAL" read from the ticket, in cents; null when not found.
  final int? declaredTotalCents;

  /// "QTD. TOTAL DE ITENS" read from the ticket; null when not found.
  final int? declaredItemCount;

  /// A legible NFC-e key/URL was found: the QR path should be suggested.
  final bool qrDetected;

  /// Signed skew slope used to de-skew (negative tilts up to the right).
  final double skewSlope;

  /// Whether the column header (DESCRICAO / VL.UNIT / TOTAL) was recognized.
  final bool headerFound;

  /// Sum of the line totals that could be established, in cents.
  int get sumOfTotalsCents =>
      items.fold(0, (acc, i) => acc + (i.effectiveTotalCents ?? 0));

  /// Whether every line has an established total (none missing a price).
  bool get allPriced => items.every((i) => !i.priceMissing);

  /// Sum matches the declared total within 1 cent (only meaningful when the
  /// declared total was read and every line is priced).
  bool get sumMatchesDeclared =>
      declaredTotalCents != null &&
      allPriced &&
      (sumOfTotalsCents - declaredTotalCents!).abs() <= 1;

  /// Item count matches the declared count (when the count was read).
  bool get countMatchesDeclared =>
      declaredItemCount != null && items.length == declaredItemCount;

  List<int> get indexesNeedingReview => [
        for (var i = 0; i < items.length; i++)
          if (items[i].needsReview) i,
      ];

  List<int> get indexesMissingPrice => [
        for (var i = 0; i < items.length; i++)
          if (items[i].priceMissing) i,
      ];
}

/// Parses the OCR of a receipt photo into line items (no-AI mode, RF-05.6,
/// T-24). It does not depend on ML Kit: the reader maps `RecognizedText` to
/// [OcrLine]s and this works on geometry + text, so it is unit-tested with
/// anonymized fixtures of real tickets.
///
/// Pipeline: estimate the skew → de-skew line centers → group lines into rows →
/// parse each row (item number ignored, optional code, description, quantity ×
/// unit price, line total) → validate (quantity × unit price vs printed total,
/// ±1 cent) → read the declared total and item count tolerantly. Products may
/// be on one or two lines; a value-only row joins the previous product only
/// when that product still lacks a price and is the immediately preceding row,
/// otherwise it stays as a line to review. Text outside the ticket column is
/// dropped; unreadable lines are surfaced to review, never dropped silently.
class ReceiptOcrParser {
  const ReceiptOcrParser({this.toleranceCents = 1});

  /// Allowed rounding difference for quantity × unit price vs printed total.
  final int toleranceCents;

  OcrParseResult parse(List<OcrLine> rawLines) {
    final lines = _dropOutsideTicket(rawLines);
    if (lines.isEmpty) {
      return OcrParseResult(
        items: const [],
        declaredTotalCents: null,
        declaredItemCount: null,
        qrDetected: false,
        skewSlope: 0,
        headerFound: false,
      );
    }

    final slope = _estimateSlope(lines);
    final x0 = _median(lines.map((l) => l.centerX).toList());
    double deskewY(OcrLine l) => l.centerY - slope * (l.centerX - x0);

    final rows = _groupRows(lines, deskewY);

    final declaredTotal = _declaredTotal(rows);
    final declaredCount = _declaredCount(rows);
    final qr = lines.any((l) => _looksLikeNfce(l.text));
    final headerFound = rows.any((r) => _isHeaderRow(r.text));

    // Items live after the column header (DESCRICAO/…) and before the totals/
    // footer block (VALOR TOTAL, QTD. DE ITENS, payment, taxes, QR). Everything
    // above the header (store, address, CNPJ, DANFE line) is skipped. If the
    // header was not recognized we scan from the top and lean on the per-row
    // filters (and warn via headerFound); if no footer is found we scan to the
    // end. Anything after the first footer row is discarded, so a trailing QR
    // URL or legend fragment never becomes a bogus item.
    final headerIdx = rows.indexWhere((r) => _isHeaderRow(r.text));
    final startIdx = headerIdx == -1 ? 0 : headerIdx + 1;
    var endIdx = rows.length;
    for (var i = startIdx; i < rows.length; i++) {
      if (_isTotalsOrFooterRow(rows[i].text)) {
        endIdx = i;
        break;
      }
    }
    final itemRows = <_Row>[];
    for (var i = startIdx; i < endIdx; i++) {
      if (_isHeaderRow(rows[i].text)) continue;
      itemRows.add(rows[i]);
    }

    final parsed = <_Partial>[];
    for (final row in itemRows) {
      final p = _parseRow(row);
      if (p != null) parsed.add(p);
    }

    final merged = _mergeTwoLine(parsed);
    final items = [for (final p in merged) _finalize(p)];

    return OcrParseResult(
      items: items,
      declaredTotalCents: declaredTotal,
      declaredItemCount: declaredCount,
      qrDetected: qr,
      skewSlope: slope,
      headerFound: headerFound,
    );
  }

  // ── Geometry ────────────────────────────────────────────────────────────

  /// Drops lines far to the right/top/bottom of the main text cluster (e.g. a
  /// keyboard behind the ticket). Uses a gap in the sorted center-x: anything
  /// past a wide gap after the bulk is considered outside the ticket.
  List<OcrLine> _dropOutsideTicket(List<OcrLine> lines) {
    if (lines.length < 4) return lines;
    final xs = lines.map((l) => l.centerX).toList()..sort();
    final bodyRight = _percentile(xs, 0.9);
    final bodyLeft = _percentile(xs, 0.1);
    final span = (bodyRight - bodyLeft).abs();
    final gap = max(400.0, span * 0.5);

    final ys = lines.map((l) => l.centerY).toList()..sort();
    final bodyTop = _percentile(ys, 0.05);
    final bodyBottom = _percentile(ys, 0.95);
    final ySpan = (bodyBottom - bodyTop).abs();
    final yGap = max(500.0, ySpan * 0.5);

    return [
      for (final l in lines)
        if (l.centerX <= bodyRight + gap &&
            l.centerX >= bodyLeft - gap &&
            l.centerY <= bodyBottom + yGap &&
            l.centerY >= bodyTop - yGap)
          l,
    ];
  }

  double _estimateSlope(List<OcrLine> lines) {
    final slopes = <double>[
      for (final l in lines)
        if (l.topWidth > 150) ?l.edgeSlope,
    ];
    if (slopes.isEmpty) return 0;
    return _median(slopes);
  }

  List<_Row> _groupRows(List<OcrLine> lines, double Function(OcrLine) y) {
    final sorted = [...lines]..sort((a, b) => y(a).compareTo(y(b)));
    final heights = sorted.map((l) => l.height).toList()..sort();
    final medianH = heights.isEmpty ? 40.0 : heights[heights.length ~/ 2];
    final threshold = max(20.0, medianH * 0.6);

    final rows = <_Row>[];
    var current = <OcrLine>[];
    double? lastY;
    for (final l in sorted) {
      final yy = y(l);
      if (lastY != null && (yy - lastY) > threshold) {
        rows.add(_Row(current));
        current = <OcrLine>[];
      }
      current.add(l);
      lastY = yy;
    }
    if (current.isNotEmpty) rows.add(_Row(current));
    return rows;
  }

  // ── Row parsing ───────────────────────────────────────────────────────────

  // Quantity and unit must be separated by a space, so a glued token in the
  // description (e.g. "120un", "1,15kg", "500g") is not mistaken for a quantity.
  static final _qtyUnitPrice = RegExp(
    r'([\dIiLlOo]+(?:[.,]\d+)?)\s+(UN|UND|KG|KO|K9|KA|KÃ|KÂ|XG)[A-Za-z]*\.?\s*[xX×]?\s*([\dOoLlGg]+(?:[.,]\d+)?)?',
    caseSensitive: false,
  );

  static final _completeMoney = RegExp(r'(?<![\dA-Za-z])(\d+(?:\.\d{3})*[.,]\d{2})(?![\d])');

  // Like _completeMoney but also rejects a token glued to a letter, so a size
  // in a description (e.g. "1,15kg", "1,5l") is not mistaken for a price when a
  // row has no quantity/unit structure.
  static final _standaloneMoney =
      RegExp(r'(?<![\dA-Za-z])(\d+(?:\.\d{3})*[.,]\d{2})(?![\dA-Za-z])');

  // A bare 1–3 digit integer standing alone in the value tail (e.g. "9" where a
  // "9,90" total was expected): a truncated/misread printed total. Whitespace-
  // bounded so it does not catch the digit inside an ST code like "T06"/"TO9".
  static final _strayTotal = RegExp(r'(?:^|\s)\d{1,3}(?:\s|$)');

  _Partial? _parseRow(_Row row) {
    final text = row.text;

    final discount = _discount(text);
    if (discount != null) {
      return _Partial(
        description: discount.$1,
        unit: 'OTHER',
        quantity: 1,
        unitPriceCents: discount.$2,
        printedTotalCents: discount.$2,
        descriptionMissing: discount.$1.isEmpty,
      );
    }

    final m = _qtyUnitPrice.firstMatch(text);
    if (m == null) {
      // No quantity/unit structure. Three shapes:
      //  • letters, no money  → a description-only row of a two-line product
      //    (clean; its value row merges in next). Not a review line.
      //  • money, no letters  → a value-only row (merges into the product above
      //    when that one still lacks a price).
      //  • letters AND money  → a line we could not fully parse: surface it to
      //    review rather than drop it.
      //  • neither            → stray digits ("009", a code fragment): noise.
      final money = _standaloneMoney.firstMatch(text);
      final desc = _descriptionOf(text.replaceAll(_standaloneMoney, ' '));
      final hasLetters = RegExp(r'[A-Za-zÀ-ÿ]').hasMatch(desc);
      if (money == null && !hasLetters) return null; // stray digits → drop
      final cents = money == null ? null : _moneyToCents(money.group(1)!);
      return _Partial(
        description: desc,
        unit: 'OTHER',
        quantity: null,
        unitPriceCents: null,
        printedTotalCents: hasLetters ? null : cents,
        descriptionMissing: !hasLetters,
        unparsed: money != null && hasLetters,
      );
    }

    final unit = _normalizeUnit(m.group(2)!);
    final quantity = _quantity(m.group(1)!);
    final weighed = unit == 'KG' || unit == 'L';
    final priceCents =
        m.group(3) == null ? null : _moneyToCents(m.group(3)!, weighed: weighed);

    // The line total is the first complete money token after the unit price.
    int? total;
    var incompleteTotal = false;
    final after = text.substring(m.end);
    final tm = _completeMoney.firstMatch(after);
    if (tm != null) {
      total = _moneyToCents(tm.group(1)!);
    } else if (priceCents != null && _strayTotal.hasMatch(after)) {
      // A bare integer sits where the total should be: the printed total was
      // truncated/misread. Keep it null and flag the line for review.
      incompleteTotal = true;
    }

    final code = _codeOf(text.substring(0, m.start));
    final desc = _descriptionOf(text.substring(0, m.start));

    return _Partial(
      description: desc,
      code: code,
      unit: unit,
      quantity: quantity,
      unitPriceCents: priceCents,
      printedTotalCents: total,
      descriptionMissing: desc.trim().isEmpty,
      incompleteTotal: incompleteTotal,
    );
  }

  /// A value-only row (quantity + price, no description) joins the previous
  /// product only when that product still has no price and is the immediately
  /// preceding row (T-24 rule). Otherwise it stays as its own line to review.
  List<_Partial> _mergeTwoLine(List<_Partial> items) {
    final out = <_Partial>[];
    for (final p in items) {
      final prev = out.isEmpty ? null : out.last;
      final isValueOnly = p.descriptionMissing &&
          (p.unitPriceCents != null || p.printedTotalCents != null);
      if (isValueOnly &&
          prev != null &&
          !prev.descriptionMissing &&
          prev.unitPriceCents == null &&
          prev.printedTotalCents == null &&
          !prev.unparsed) {
        out[out.length - 1] = prev.copyWithValue(p);
      } else {
        out.add(p);
      }
    }
    return out;
  }

  OcrParsedItem _finalize(_Partial p) {
    final qty = p.quantity;
    final price = p.unitPriceCents;
    final printed = p.printedTotalCents;

    int? computed;
    if (qty != null && price != null) computed = (qty * price).round();

    int? effective;
    TotalSource source;
    var needsReview = p.unparsed;

    final priceMissing = price == null;
    if (priceMissing) {
      effective = null;
      source = TotalSource.missing;
      needsReview = true;
    } else if (printed == null && p.incompleteTotal) {
      // A total was printed but came through truncated/garbled: propose the
      // computed value and flag the line, rather than treat it as absent.
      effective = computed;
      source = TotalSource.mismatch;
      needsReview = true;
    } else if (printed == null) {
      effective = computed;
      source = TotalSource.calculated;
    } else if (computed == null) {
      effective = printed;
      source = TotalSource.read;
    } else if ((printed - computed).abs() <= toleranceCents) {
      effective = printed;
      source = TotalSource.read;
    } else {
      effective = computed; // propose the computed total
      source = TotalSource.mismatch;
      needsReview = true;
    }

    if (p.descriptionMissing) needsReview = true;

    return OcrParsedItem(
      description: p.description,
      unit: p.unit,
      quantity: qty,
      unitPriceCents: price,
      printedTotalCents: printed,
      effectiveTotalCents: effective,
      totalSource: source,
      code: p.code,
      descriptionMissing: p.descriptionMissing,
      priceMissing: priceMissing,
      needsReview: needsReview,
    );
  }

  // ── Field extraction ──────────────────────────────────────────────────────

  /// The barcode in the pre-quantity text: a long, mostly-digit token (may be
  /// garbled, may contain a stray comma). Null when absent (no-code product).
  String? _codeOf(String pre) {
    for (final token in pre.split(RegExp(r'\s+'))) {
      final digits = _fixNum(token).replaceAll(RegExp(r'[^\d]'), '');
      if (token.length >= 8 && digits.length >= token.length * 0.6) {
        return token;
      }
    }
    return null;
  }

  /// Description = pre-quantity text without the leading item number and the
  /// code. The item number (first short token) is ignored — it is unreliable.
  String _descriptionOf(String pre) {
    final tokens = pre.trim().split(RegExp(r'\s+'))
      ..removeWhere((t) => t.isEmpty);
    if (tokens.isEmpty) return '';
    final code = _codeOf(pre);
    final out = <String>[];
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      if (i == 0 && t.length <= 3 && code != t) continue; // item number
      if (t == code) continue;
      out.add(t);
    }
    return out.join(' ').trim();
  }

  /// A discount line (RF: negative total). Returns (description, negativeCents).
  (String, int)? _discount(String text) {
    if (!RegExp(r'desc|desconto', caseSensitive: false).hasMatch(text)) {
      return null;
    }
    final m = _completeMoney.firstMatch(text);
    if (m == null) return null;
    final cents = _moneyToCents(m.group(1)!);
    if (cents == null) return null;
    final desc = text
        .replaceAll(_completeMoney, '')
        .replaceAll(RegExp(r'[-]'), '')
        .trim();
    return (desc, -cents.abs());
  }

  // ── Declared total / count ──────────────────────────────────────────────

  int? _declaredTotal(List<_Row> rows) {
    for (final r in rows) {
      final t = r.text;
      if (_isHeaderRow(t)) continue;
      if (RegExp(r'val\s*or\s*total|valor\s*total|vl\.?\s*total',
              caseSensitive: false)
          .hasMatch(t)) {
        int? best;
        for (final mm in _completeMoney.allMatches(t)) {
          final c = _moneyToCents(mm.group(1)!);
          if (c != null && (best == null || c > best)) best = c;
        }
        if (best != null) return best;
      }
    }
    return null;
  }

  int? _declaredCount(List<_Row> rows) {
    for (final r in rows) {
      final t = r.text;
      if (RegExp(r'it[eé]ns|it[eé]hs|total\s*de\s*it', caseSensitive: false)
          .hasMatch(t)) {
        // The count sits as a short, purely numeric token; tolerate G/D/O→0 and
        // L/I→1 confusions, but only for a token made ONLY of digit-glyphs — so
        // a garbled word like "TüTAL" (TOTAL) is not mined for a stray "1".
        for (final token in t.split(RegExp(r'\s+'))) {
          if (!RegExp(r'^[\dOoDQGLlIi]{1,4}$').hasMatch(token)) continue;
          final digits = _fixNum(token).replaceAll(RegExp(r'[^\d]'), '');
          if (digits.isNotEmpty && digits.length <= 4) {
            final n = int.tryParse(digits);
            if (n != null && n > 0 && n < 1000) return n;
          }
        }
      }
    }
    return null;
  }

  bool _isHeaderRow(String t) =>
      RegExp(r'descri|vl\.?\s*unit|unit\s*st|st\s*total|vlunit',
              caseSensitive: false)
          .hasMatch(t) &&
      !_qtyUnitPrice.hasMatch(t);

  bool _isTotalsOrFooterRow(String t) => RegExp(
        r'val\s*or\s*total|valor\s*total|it[eé]ns|it[eé]hs|'
        r'cart[aã]o|d[eé]bito|cr[eé]dito|dinheiro|troco|'
        r'cnpj|cpf|consumidor|chave\s*de\s*acess|protocol|'
        r'trib|tribut|fonte|emiss|consulte|volte\s*sempre|cielo|nfce|'
        r'documento\s*aux|lj\s*:|cx\s*:|ecf',
        caseSensitive: false,
      ).hasMatch(t);

  bool _looksLikeNfce(String t) =>
      RegExp(r'nfce|chave\s*de\s*acess|consulta.?publica|fazenda\.',
              caseSensitive: false)
          .hasMatch(t) ||
      RegExp(r'\d{40,}').hasMatch(_fixNum(t));

  // ── Number helpers (O/0, L/1, G/0 confusions; point or comma) ─────────────

  static String _fixNum(String s) => s
      .replaceAll(RegExp(r'[OoDQ]'), '0')
      .replaceAll(RegExp(r'[LlIi]'), '1')
      .replaceAll('G', '0');

  double? _quantity(String raw) {
    final s = _fixNum(raw).replaceAll(RegExp(r'[^\d.,]'), '').replaceAll(',', '.');
    if (s.isEmpty) return null;
    // Keep only the first decimal point.
    final firstDot = s.indexOf('.');
    final cleaned = firstDot == -1
        ? s
        : s.substring(0, firstDot + 1) + s.substring(firstDot + 1).replaceAll('.', '');
    return double.tryParse(cleaned);
  }

  /// Parses a money token to cents. [weighed] prices and plain integers without
  /// a decimal part are treated as incomplete (null): a weighed unit price
  /// always has decimals, and a single decimal digit (e.g. `5.4`) is a partial
  /// read.
  int? _moneyToCents(String raw, {bool weighed = false}) {
    final s = _fixNum(raw).replaceAll(RegExp(r'[^\d.,]'), '');
    if (s.isEmpty) return null;
    final sep = max(s.lastIndexOf(','), s.lastIndexOf('.'));
    if (sep == -1) {
      if (weighed) return null; // weighed price must have decimals
      final v = int.tryParse(s);
      return v == null ? null : v * 100;
    }
    final frac = s.substring(sep + 1).replaceAll(RegExp(r'[.,]'), '');
    if (frac.length == 1) return null; // single decimal → incomplete
    final intPart = s.substring(0, sep).replaceAll(RegExp(r'[.,]'), '');
    final whole = int.tryParse(intPart.isEmpty ? '0' : intPart);
    final cents = int.tryParse(frac.padRight(2, '0').substring(0, 2));
    if (whole == null || cents == null) return null;
    return whole * 100 + cents;
  }

  String _normalizeUnit(String raw) {
    final t = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[ãâá]'), 'a');
    if (t.startsWith('un')) return 'UN';
    if (t.startsWith('k') || t.startsWith('xg')) return 'KG';
    if (t == 'l') return 'L';
    return 'OTHER';
  }

  // ── Stats ─────────────────────────────────────────────────────────────────

  static double _median(List<double> xs) {
    if (xs.isEmpty) return 0;
    final s = [...xs]..sort();
    final mid = s.length ~/ 2;
    return s.length.isOdd ? s[mid] : (s[mid - 1] + s[mid]) / 2;
  }

  static double _percentile(List<double> sorted, double p) {
    if (sorted.isEmpty) return 0;
    final idx = (p * (sorted.length - 1)).round().clamp(0, sorted.length - 1);
    return sorted[idx];
  }
}

/// A de-skewed row: its lines sorted left→right, with the joined text.
class _Row {
  _Row(List<OcrLine> lines)
      : lines = ([...lines]..sort((a, b) => a.centerX.compareTo(b.centerX)));
  final List<OcrLine> lines;
  String get text => lines.map((l) => l.text).join(' ');
}

/// A partially parsed line, before validation/finalization.
class _Partial {
  _Partial({
    required this.description,
    required this.unit,
    required this.quantity,
    required this.unitPriceCents,
    required this.printedTotalCents,
    required this.descriptionMissing,
    this.code,
    this.unparsed = false,
    this.incompleteTotal = false,
  });

  final String description;
  final String? code;
  final String unit;
  final double? quantity;
  final int? unitPriceCents;
  final int? printedTotalCents;
  final bool descriptionMissing;
  final bool unparsed;
  final bool incompleteTotal;

  _Partial copyWithValue(_Partial value) => _Partial(
        description: description,
        code: code,
        unit: value.unit,
        quantity: value.quantity,
        unitPriceCents: value.unitPriceCents,
        printedTotalCents: value.printedTotalCents,
        descriptionMissing: false,
        unparsed: unparsed,
        incompleteTotal: value.incompleteTotal,
      );
}
