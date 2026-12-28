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

/// The SEFAZ page loaded, but it is not a receipt we can read: an unrecognized
/// layout, a challenge page, or a critical field (no items, emission date)
/// missing. The page is HTML for people, not an API (RF-01.4).
class SefazParseException extends ReceiptReadException {
  const SefazParseException(super.message);
}

/// The SEFAZ page loaded but says the receipt is not available (not found /
/// not yet published). Distinct from [SefazParseException] so the UI can tell
/// the user the note is unavailable rather than that the page was unreadable
/// (RF-01.4, T-27).
class ReceiptUnavailableException extends ReceiptReadException {
  const ReceiptUnavailableException(super.message);
}

/// The chosen photo could not be decoded as an image (T-09).
class ReceiptImageException extends ReceiptReadException {
  const ReceiptImageException(super.message);
}

/// The scanned QR is not a usable NFC-e consultation URL (not a URL, no host,
/// or empty). The app should offer the photo path instead (T-27).
class InvalidQrException extends ReceiptReadException {
  const InvalidQrException(super.message);
}

/// The QR points to an official-looking host whose state (UF) is not supported
/// yet — today only São Paulo. Other states are a future task. Carries [host]
/// (never the full URL or `p`) so the UI can build a precise message (T-27).
class UnsupportedStateException extends ReceiptReadException {
  UnsupportedStateException(this.host) : super('Unsupported SEFAZ host.');

  /// The unsupported host, e.g. `www.nfce.fazenda.rj.gov.br`.
  final String host;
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
