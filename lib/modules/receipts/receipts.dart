/// Public API of the receipts module (RF-01).
///
/// Only this file may be imported by other modules.
library;

export 'domain/receipt_draft.dart' show ReceiptDraft, ReceiptItemDraft;
export 'domain/receipt_exceptions.dart'
    show ReceiptReadException, SefazFetchException, SefazParseException;
export 'presentation/qr_scanner_screen.dart' show QrScannerScreen;
export 'presentation/receipt_providers.dart'
    show receiptQrReaderProvider, sefazClientProvider;
