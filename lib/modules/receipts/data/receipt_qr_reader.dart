import 'package:monatiza/modules/receipts/data/sefaz_html_parser.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_client.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_endpoints.dart';

/// Reads a receipt from the URL encoded in an NFC-e QR code (RF-01): fetches the
/// SEFAZ page with [SefazClient] and parses it with [SefazHtmlParser].
class ReceiptQrReader {
  const ReceiptQrReader({
    required SefazClient client,
    SefazHtmlParser parser = const SefazHtmlParser(),
  })  : _sefaz = client,
        _htmlParser = parser;

  final SefazClient _sefaz;
  final SefazHtmlParser _htmlParser;

  /// Returns the draft for the receipt at [qrUrl]. The URL is validated and
  /// normalized first (official host, http→https, short `/qrcode` path rewritten
  /// to the full consultation page — T-27). Throws a [ReceiptReadException]
  /// (invalid QR, unsupported state, fetch or parse) on failure.
  Future<ReceiptDraft> read(String qrUrl) async {
    final target = SefazEndpoints.resolve(qrUrl);
    final html = await _sefaz.fetch(target.toString());
    return _htmlParser.parse(html);
  }
}
