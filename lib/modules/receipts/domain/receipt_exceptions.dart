/// Errors raised while reading a receipt from a QR/SEFAZ page (RF-01).
sealed class ReceiptReadException implements Exception {
  const ReceiptReadException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The SEFAZ page could not be fetched (no network, timeout, non-200, …).
class SefazFetchException extends ReceiptReadException {
  const SefazFetchException(super.message);
}

/// The SEFAZ HTML could not be parsed, or a critical field (items, total,
/// emission date) was missing. The page is HTML for people, not an API, so it
/// may change or return a challenge/error page (RF-01.4).
class SefazParseException extends ReceiptReadException {
  const SefazParseException(super.message);
}

/// The chosen photo could not be decoded as an image (T-09).
class ReceiptImageException extends ReceiptReadException {
  const ReceiptImageException(super.message);
}

/// A receipt with the same (non-empty) NFC-e access key is already stored, so
/// it is not saved again (RF-02.4, T-10).
class DuplicateReceiptException implements Exception {
  const DuplicateReceiptException(this.accessKey);

  /// The access key that already exists.
  final String accessKey;

  @override
  String toString() => 'DuplicateReceiptException: $accessKey';
}
