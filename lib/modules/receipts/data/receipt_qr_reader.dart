import 'package:monatiza/modules/receipts/data/sefaz_html_parser.dart';
import 'package:monatiza/modules/receipts/domain/receipt_draft.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_client.dart';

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

  /// Returns the draft for the receipt at [qrUrl]. Throws a
  /// [ReceiptReadException] (fetch or parse) on failure.
  Future<ReceiptDraft> read(String qrUrl) async {
    final trimmed = qrUrl.trim();
    if (trimmed.isEmpty) {
      throw const SefazFetchException('Empty QR code.');
    }
    final html = await _sefaz.fetch(trimmed);
    return _htmlParser.parse(html);
  }
}
