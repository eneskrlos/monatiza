import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// Renders [data] as a QR code with a tiny [CustomPainter] over the pure-Dart
/// `qr` package (no widget dependency). It is always drawn black-on-white, with
/// a white quiet-zone border, regardless of the app theme, so any scanner can
/// read it.
class PairingQrView extends StatelessWidget {
  const PairingQrView({super.key, required this.data, this.size = 240});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = QrImage(
      QrCode(
        payload: QrPayload.fromString(data),
        errorCorrectLevel: QrErrorCorrectLevel.medium,
      ),
    );
    return Container(
      width: size,
      height: size,
      color: const Color(0xFFFFFFFF),
      padding: const EdgeInsets.all(12),
      child: CustomPaint(painter: _QrPainter(image)),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.image);

  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    final count = image.moduleCount;
    if (count == 0) return;
    final cell = size.width / count;
    final black = Paint()
      ..color = const Color(0xFF000000)
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;

    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (image.isDark(row, col)) {
          // +0.5 overlap avoids hairline gaps between modules.
          canvas.drawRect(
            Rect.fromLTWH(col * cell, row * cell, cell + 0.5, cell + 0.5),
            black,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.image != image;
}
