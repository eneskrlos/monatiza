import 'package:firebase_ai/firebase_ai.dart';

import 'package:monatiza/modules/ai/data/ai_error_mapper.dart';
import 'package:monatiza/modules/ai/data/ai_receipt_prompt.dart';
import 'package:monatiza/modules/ai/data/ai_receipt_response_parser.dart';
import 'package:monatiza/modules/ai/data/ai_receipt_schema.dart';
import 'package:monatiza/modules/ai/data/firebase_ai_categorizer.dart' show FirebaseAiCategorizer;
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart' show AiUsage;
import 'package:monatiza/modules/ai/domain/ai_receipt_reader.dart';

/// [AiReceiptReader] backed by Gemini via Firebase AI Logic (RF-04, D-20/D-48).
///
/// One call sends the (reduced) photo plus the category list and receives the
/// structured extraction of plan.md §6. No Gemini API key lives in the app. The
/// model is built per request because the response schema embeds the current
/// leaf categories.
class FirebaseAiReceiptReader implements AiReceiptReader {
  FirebaseAiReceiptReader({
    FirebaseAI? ai,
    String model = FirebaseAiCategorizer.defaultModel,
  })  : _firebaseAi = ai ?? FirebaseAI.googleAI(),
        _modelId = model;

  final FirebaseAI _firebaseAi;
  final String _modelId;

  @override
  Future<AiReceiptExtraction> readFromImage(AiReceiptImage image) async {
    final model = _firebaseAi.generativeModel(
      model: _modelId,
      systemInstruction: Content.system(aiReceiptSystemPrompt),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: buildReceiptSchema(image.leafCategories),
      ),
    );

    final GenerateContentResponse response;
    try {
      response = await model.generateContent([
        Content.multi([
          TextPart(buildReceiptCategoriesText(image.leafCategories)),
          InlineDataPart(image.mimeType, image.bytes),
        ]),
      ]);
    } on Object catch (error) {
      throw mapAiError(error);
    }

    final usageMetadata = response.usageMetadata;
    return parseReceiptExtraction(
      response.text,
      allowedReceiptCategories(image.leafCategories),
      AiUsage(
        inputTokens: usageMetadata?.promptTokenCount ?? 0,
        outputTokens: usageMetadata?.candidatesTokenCount ?? 0,
      ),
    );
  }
}
