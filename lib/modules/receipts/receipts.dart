/// Public API of the receipts module (RF-01).
///
/// Only this file may be imported by other modules.
library;

export 'domain/duplicate_finder.dart' show DuplicateCandidate, PossibleDuplicate;
export 'domain/photo_read_result.dart' show PhotoReadResult;
export 'domain/receipt_draft.dart' show ReceiptDraft, ReceiptItemDraft;
export 'domain/receipt_exceptions.dart'
    show
        ReceiptReadException,
        SefazFetchException,
        SefazParseException,
        ReceiptImageException,
        InvalidQrException,
        UnsupportedStateException,
        ReceiptUnavailableException;
export 'presentation/photo_receipt_screen.dart' show PhotoReceiptScreen;
export 'presentation/duplicate_message.dart' show possibleDuplicateMessage;
export 'presentation/qr_key_scanner_screen.dart' show QrKeyScannerScreen;
export 'presentation/qr_scanner_screen.dart' show QrScannerScreen;
export 'presentation/receipt_review_screen.dart'
    show ReceiptReviewScreen, ReceiptReviewArgs;
export 'presentation/receipt_providers.dart'
    show
        receiptQrReaderProvider,
        sefazClientProvider,
        imageReducerProvider,
        photoReceiptReaderProvider,
        receiptDuplicateFinderProvider;
