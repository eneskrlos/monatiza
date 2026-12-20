/// Public API of the ai module (RF-04/RF-05).
///
/// Only this file may be imported by other modules.
library;

export 'domain/ai_categorizer.dart'
    show
        AiCategorizer,
        AiProductInput,
        AiCategorizationRequest,
        AiCategorySuggestion,
        AiCategorizationResult,
        AiUsage;
export 'domain/ai_exceptions.dart'
    show
        AiException,
        AiQuotaExhaustedException,
        AiUnavailableException,
        AiInvalidResponseException,
        AiNotConfiguredException;
export 'domain/ai_manual_switch.dart' show AiManualSwitch;
export 'domain/ai_quota.dart'
    show
        AiQuota,
        AiMode,
        AiAvailability,
        kAiFreeTierDailyRequests,
        kAiQuotaWarningFraction;
export 'domain/ai_receipt_reader.dart'
    show AiReceiptReader, AiReceiptImage, AiReceiptItem, AiReceiptExtraction;
export 'presentation/ai_providers.dart'
    show
        firebaseReadyProvider,
        aiCategorizerProvider,
        aiReceiptReaderProvider,
        aiUsageRecorderProvider,
        aiUsageCounterProvider,
        aiManualSwitchProvider,
        aiGateProvider,
        aiAvailabilityProvider;
