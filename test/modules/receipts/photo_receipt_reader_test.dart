import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:monatiza/modules/ai/ai.dart'
    show
        AiException,
        AiReceiptExtraction,
        AiReceiptImage,
        AiReceiptItem,
        AiReceiptReader,
        AiUnavailableException,
        AiUsage;
import 'package:monatiza/modules/receipts/data/image_reducer.dart';
import 'package:monatiza/modules/receipts/data/photo_receipt_reader.dart';

/// Records the request and returns a canned extraction.
class _FakeAiReceiptReader implements AiReceiptReader {
  AiReceiptImage? lastImage;

  @override
  Future<AiReceiptExtraction> readFromImage(AiReceiptImage image) async {
    lastImage = image;
    return const AiReceiptExtraction(
      merchant: 'Shibata',
      cnpj: '50.472.851/0001-05',
      accessKey: '3526...',
      issuedAt: '2026-12-11T09:17:46-03:00',
      paymentMethod: 'Cartão de Débito',
      totalCents: 5398,
      usage: AiUsage(inputTokens: 100, outputTokens: 50),
      items: [
        AiReceiptItem(
          code: '7891150020689',
          description: 'L.ROUPA OMO',
          quantity: 1,
          unit: 'UN',
          unitPriceCents: 4299,
          totalPriceCents: 4299,
          category: 'Limpeza',
        ),
        AiReceiptItem(
          description: 'PRODUTO X',
          quantity: 1,
          unit: 'UN',
          unitPriceCents: 1099,
          totalPriceCents: 1099,
          category: 'Sem categoria',
          suggestedNewCategory: 'Pet',
        ),
      ],
    );
  }
}

class _ThrowingAiReceiptReader implements AiReceiptReader {
  @override
  Future<AiReceiptExtraction> readFromImage(AiReceiptImage image) async =>
      throw const AiUnavailableException();
}

Uint8List _smallJpeg() {
  final image = img.Image(width: 40, height: 30);
  img.fill(image, color: img.ColorRgb8(10, 20, 30));
  return img.encodeJpg(image);
}

void main() {
  const reducer = ImageReducer(maxLongSide: 1500);

  test('reduces the image, calls the AI and maps to a draft + suggestions',
      () async {
    final fake = _FakeAiReceiptReader();
    final reader = PhotoReceiptReader(reducer: reducer, aiReader: fake);

    final result = await reader.read(
      _smallJpeg(),
      leafCategories: ['Limpeza', 'Comida'],
    );

    // The AI received the reduced bytes and the categories.
    expect(fake.lastImage, isNotNull);
    expect(fake.lastImage!.mimeType, 'image/jpeg');
    expect(fake.lastImage!.leafCategories, ['Limpeza', 'Comida']);
    expect(fake.lastImage!.bytes.isNotEmpty, isTrue);

    // The extraction is mapped to a ReceiptDraft (no per-item category there).
    expect(result.draft.merchant, 'Shibata');
    expect(result.draft.totalCents, 5398);
    expect(result.draft.issuedAt, '2026-12-11T09:17:46-03:00');
    expect(result.draft.items.length, 2);
    expect(result.draft.items[0].description, 'L.ROUPA OMO');
    expect(result.draft.items[0].totalPriceCents, 4299);

    // Suggestions are aligned by position (index).
    expect(result.suggestions.length, 2);
    expect(result.suggestions[0].index, 0);
    expect(result.suggestions[0].category, 'Limpeza');
    expect(result.suggestions[0].suggestedNewCategory, isNull);
    expect(result.suggestions[1].index, 1);
    expect(result.suggestions[1].category, 'Sem categoria');
    expect(result.suggestions[1].suggestedNewCategory, 'Pet');

    // Usage is carried for ai_usage (RF-05.2).
    expect(result.usage.inputTokens, 100);
    expect(result.usage.outputTokens, 50);
  });

  test('propagates an AI failure as an AiException', () async {
    final reader = PhotoReceiptReader(
      reducer: reducer,
      aiReader: _ThrowingAiReceiptReader(),
    );
    expect(
      () => reader.read(_smallJpeg(), leafCategories: const ['Comida']),
      throwsA(isA<AiException>()),
    );
  });
}
