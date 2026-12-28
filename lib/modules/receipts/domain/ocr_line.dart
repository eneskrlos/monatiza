import 'dart:math';

/// One OCR text line with its geometry, kept independent of the `google_mlkit`
/// plugin so the receipt parser can be unit-tested with fixtures (T-24).
///
/// [corners] are the four corners of the line box in image pixels, clockwise
/// from the top-left: `[topLeft, topRight, bottomRight, bottomLeft]` — the same
/// order ML Kit's `TextLine.cornerPoints` uses. They carry the real rotation of
/// a tilted receipt, which the parser needs to de-skew the lines into rows.
class OcrLine {
  OcrLine({required this.text, required this.corners})
      : assert(corners.length == 4, 'a line has four corners');

  final String text;
  final List<Point<double>> corners;

  Point<double> get _tl => corners[0];
  Point<double> get _tr => corners[1];
  Point<double> get _br => corners[2];
  Point<double> get _bl => corners[3];

  double get centerX => (_tl.x + _tr.x + _br.x + _bl.x) / 4;
  double get centerY => (_tl.y + _tr.y + _br.y + _bl.y) / 4;

  double get left => [_tl.x, _tr.x, _br.x, _bl.x].reduce(min);
  double get right => [_tl.x, _tr.x, _br.x, _bl.x].reduce(max);
  double get top => [_tl.y, _tr.y, _br.y, _bl.y].reduce(min);
  double get bottom => [_tl.y, _tr.y, _br.y, _bl.y].reduce(max);

  /// Horizontal span of the top edge, used to weight slope estimates (a wider
  /// line gives a more reliable angle).
  double get topWidth => _tr.x - _tl.x;

  /// Height of the line, used to size the row-grouping gap.
  double get height => ((_bl.y - _tl.y) + (_br.y - _tr.y)) / 2;

  /// Signed slope of the top edge (dy/dx): negative tilts up to the right,
  /// positive tilts down to the right. Null when the line is too narrow to
  /// measure.
  double? get edgeSlope {
    final dx = _tr.x - _tl.x;
    if (dx.abs() < 1) return null;
    return (_tr.y - _tl.y) / dx;
  }
}
