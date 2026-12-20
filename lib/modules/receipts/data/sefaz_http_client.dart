import 'dart:convert';
import 'dart:io';

import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_client.dart';

/// [SefazClient] backed by `dart:io` `HttpClient` (RF-01, D-47).
///
/// Sends a generic, non-identifying User-Agent (no personal data). SEFAZ pages
/// are UTF-8. If the page returns a bot-challenge or error page instead of the
/// receipt, the parser raises a controlled error and the app can fall back to
/// photo/AI (RF-01.3).
class SefazHttpClient implements SefazClient {
  const SefazHttpClient();

  static const String _userAgent = 'Monatiza/1.0';
  static const Duration _timeout = Duration(seconds: 20);

  @override
  Future<String> fetch(String url) async {
    final Uri uri;
    try {
      uri = Uri.parse(url);
    } on FormatException {
      throw SefazFetchException('Invalid URL: $url');
    }

    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw SefazFetchException('HTTP ${response.statusCode}');
      }
      return await response.transform(utf8.decoder).join();
    } on SefazFetchException {
      rethrow;
    } on Exception catch (e) {
      throw SefazFetchException('Could not reach SEFAZ: $e');
    } finally {
      client.close(force: true);
    }
  }
}
