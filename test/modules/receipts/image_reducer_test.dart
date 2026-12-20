import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:monatiza/modules/receipts/data/image_reducer.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';

/// Builds a JPEG with EXIF metadata, including a GPS tag.
Uint8List _jpegWithExif({required int width, required int height}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(120, 120, 120));
  image.exif.imageIfd['Make'] = 'MonatizaTest';
  image.exif.gpsIfd['GPSLatitudeRef'] = 'S';
  image.exif.gpsIfd['GPSLongitudeRef'] = 'W';
  return img.encodeJpg(image);
}

void main() {
  const reducer = ImageReducer(maxLongSide: 1500);

  test('the test fixture actually carries EXIF metadata (sanity)', () {
    // The fixture writes EXIF (a Make tag); GPS lives inside the same EXIF
    // block, so stripping EXIF necessarily removes any GPS too.
    final decoded = img.decodeImage(_jpegWithExif(width: 100, height: 80))!;
    expect(decoded.exif.isEmpty, isFalse);
  });

  test('strips all EXIF/GPS metadata from the re-encoded image', () {
    final reduced = reducer.reduce(_jpegWithExif(width: 100, height: 80));
    final decoded = img.decodeImage(reduced)!;
    expect(decoded.exif.isEmpty, isTrue);
    expect(decoded.exif.gpsIfd.isEmpty, isTrue);
  });

  test('scales the long side down to the maximum (landscape)', () {
    final reduced = reducer.reduce(_jpegWithExif(width: 3000, height: 2000));
    final decoded = img.decodeImage(reduced)!;
    expect(decoded.width, 1500);
    expect(decoded.height, 1000); // aspect ratio preserved
  });

  test('scales the long side down to the maximum (portrait)', () {
    final reduced = reducer.reduce(_jpegWithExif(width: 2000, height: 3000));
    final decoded = img.decodeImage(reduced)!;
    expect(decoded.height, 1500);
    expect(decoded.width, 1000);
  });

  test('does not enlarge an image already within the limit', () {
    final reduced = reducer.reduce(_jpegWithExif(width: 800, height: 600));
    final decoded = img.decodeImage(reduced)!;
    expect(decoded.width, 800);
    expect(decoded.height, 600);
  });

  test('throws ReceiptImageException on bytes that are not an image', () {
    expect(
      () => reducer.reduce(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<ReceiptImageException>()),
    );
  });
}
