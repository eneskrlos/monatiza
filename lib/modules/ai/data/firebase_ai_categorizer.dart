import 'package:firebase_ai/firebase_ai.dart';

import 'package:monatiza/modules/ai/data/ai_error_mapper.dart';
import 'package:monatiza/modules/ai/data/ai_prompt.dart';
import 'package:monatiza/modules/ai/data/ai_response_parser.dart';
import 'package:monatiza/modules/ai/data/ai_schema.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart';

/// [AiCategorizer] backed by Gemini via Firebase AI Logic (RF-04, D-20/D-48).
///
/// No Gemini API key lives in the app: Firebase manages it. The model is built
/// per request because the response schema embeds the current leaf categories.
class FirebaseAiCategorizer implements AiCategorizer {
  FirebaseAiCategorizer({FirebaseAI? ai, String model = defaultModel})
      : _firebaseAi = ai ?? FirebaseAI.googleAI(),
        _modelId = model;

  /// Confirmed model id (D-48).
  static const String defaultModel = 'gemini-3.5-flash-lite';

  final FirebaseAI _firebaseAi;
  final String _modelId;

  @override
  Future<AiCategorizationResult> categorize(
    AiCategorizationRequest request,
  ) async {
    final model = _firebaseAi.generativeModel(
      model: _modelId,
      systemInstruction: Content.system(aiSystemPrompt),
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: buildCategorizationSchema(request.leafCategories),
      ),
    );

    final GenerateContentResponse response;
    try {
      response =
          await model.generateContent([Content.text(buildUserContent(request))]);
    } on Object catch (error) {
      throw mapAiError(error);
    }

    final suggestions = parseCategorization(
      response.text,
      allowedCategories(request.leafCategories),
    );
    final usageMetadata = response.usageMetadata;
    return AiCategorizationResult(
      suggestions: suggestions,
      usage: AiUsage(
        inputTokens: usageMetadata?.promptTokenCount ?? 0,
        outputTokens: usageMetadata?.candidatesTokenCount ?? 0,
      ),
    );
  }
}
