import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';

/// Reduces a receipt photo before sending it to Gemini (RF-04.6): scales the
/// long side down to [maxLongSide] px and re-encodes as JPEG. It also strips
/// all metadata (EXIF, including GPS) by clearing it before encoding, so the
/// location where the photo was taken never leaves the device (D-54).
class ImageReducer {
  const ImageReducer({this.maxLongSide = 1500, this.quality = 85});

  /// Target for the longer side, in pixels (~1.500 px per RF-04.6).
  final int maxLongSide;

  /// JPEG quality (0–100) used when re-encoding.
  final int quality;

  /// Decodes [bytes], scales down if needed, strips metadata and returns JPEG
  /// bytes. Throws [ReceiptImageException] if [bytes] is not a decodable image.
  Uint8List reduce(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      throw const ReceiptImageException('The photo could not be decoded.');
    }

    final longSide = decoded.width >= decoded.height
        ? decoded.width
        : decoded.height;

    var image = decoded;
    if (longSide > maxLongSide) {
      image = decoded.width >= decoded.height
          ? img.copyResize(decoded, width: maxLongSide)
          : img.copyResize(decoded, height: maxLongSide);
    }

    // Drop every metadata record (EXIF/GPS) before re-encoding (D-54).
    image.exif = img.ExifData();

    return img.encodeJpg(image, quality: quality);
  }
}
