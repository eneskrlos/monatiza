import 'dart:typed_data';

import 'package:monatiza/modules/ai/ai.dart'
    show AiCategorySuggestion, AiReceiptImage, AiReceiptReader;
import 'package:monatiza/modules/receipts/data/image_reducer.dart';
import 'package:monatiza/modules/receipts/domain/photo_read_result.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';

/// Reads a receipt from a photo (RF-01.3 / RF-04): reduces the image, sends it
/// to the AI reader and maps the extraction to a [ReceiptDraft] plus the
/// per-line category suggestions. Nothing is persisted here; review and saving
/// are T-10. Throws a `ReceiptImageException` if the photo cannot be decoded,
/// or an `AiException` subclass on an AI failure.
class PhotoReceiptReader {
  PhotoReceiptReader({
    required ImageReducer reducer,
    required AiReceiptReader aiReader,
  })  : _imageReducer = reducer,
        _receiptReader = aiReader;

  final ImageReducer _imageReducer;
  final AiReceiptReader _receiptReader;

  Future<PhotoReadResult> read(
    Uint8List photoBytes, {
    required List<String> leafCategories,
  }) async {
    final reduced = _imageReducer.reduce(photoBytes);
    final extraction = await _receiptReader.readFromImage(
      AiReceiptImage(bytes: reduced, leafCategories: leafCategories),
    );

    final items = <ReceiptItemDraft>[];
    final suggestions = <AiCategorySuggestion>[];
    for (var i = 0; i < extraction.items.length; i++) {
      final item = extraction.items[i];
      items.add(
        ReceiptItemDraft(
          code: item.code,
          description: item.description,
          quantity: item.quantity,
          unit: item.unit,
          unitPriceCents: item.unitPriceCents,
          totalPriceCents: item.totalPriceCents,
        ),
      );
      suggestions.add(
        AiCategorySuggestion(
          index: i,
          category: item.category,
          suggestedNewCategory: item.suggestedNewCategory,
        ),
      );
    }

    return PhotoReadResult(
      draft: ReceiptDraft(
        items: items,
        totalCents: extraction.totalCents,
        issuedAt: extraction.issuedAt,
        merchant: extraction.merchant,
        cnpj: extraction.cnpj,
        accessKey: extraction.accessKey,
        paymentMethod: extraction.paymentMethod,
      ),
      suggestions: suggestions,
      usage: extraction.usage,
    );
  }
}
