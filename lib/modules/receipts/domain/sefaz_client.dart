/// Fetches the raw HTML of a SEFAZ public NFC-e consultation page (RF-01). The
/// interface lives in `domain/`; the `dart:io` implementation in `data/` (D-25)
/// so it can be mocked in tests.
abstract interface class SefazClient {
  /// Returns the HTML at [url]. Throws a [SefazFetchException] on failure.
  Future<String> fetch(String url);
}
