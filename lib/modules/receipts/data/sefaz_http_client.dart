import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_client.dart';

/// [SefazClient] backed by `dart:io` `HttpClient` (RF-01, D-47).
///
/// Sends a generic, non-identifying User-Agent (no personal data). The URL is
/// already validated and normalized by `SefazEndpoints.resolve` before it gets
/// here (T-27, D-74), so this layer only downloads and decodes.
///
/// SEFAZ-SP sits behind an anti-bot WAF that resets the connection to
/// non-browser clients intermittently, even on a good receipt, so a connection
/// reset / timeout is retried a few times before giving up (T-27). The page is
/// decoded with the charset the response declares (UTF-8, falling back to
/// latin1) instead of assuming UTF-8.
class SefazHttpClient implements SefazClient {
  const SefazHttpClient({
    this.retryDelay = const Duration(milliseconds: 600),
    this.maxAttempts = 3,
  });

  static const String _userAgent = 'Monatiza/1.0';
  static const Duration _timeout = Duration(seconds: 20);

  /// Pause between retries after a transient failure.
  final Duration retryDelay;

  /// Total attempts (first try + retries) before giving up.
  final int maxAttempts;

  @override
  Future<String> fetch(String url) async {
    final Uri uri;
    try {
      uri = Uri.parse(url);
    } on FormatException {
      throw const SefazFetchException('Invalid URL.');
    }

    _TransientFetchException? last;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await _fetchOnce(uri);
      } on _TransientFetchException catch (e) {
        last = e;
        if (attempt < maxAttempts) {
          await Future<void>.delayed(retryDelay);
        }
      }
    }
    // Every attempt hit a transient network failure (likely the WAF reset).
    throw SefazFetchException(last!.message);
  }

  /// A single download attempt. Connection-level failures (reset, timeout) are
  /// raised as [_TransientFetchException] so [fetch] can retry them; a definite
  /// HTTP status or any other error becomes a [SefazFetchException] right away.
  Future<String> _fetchOnce(Uri uri) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw SefazFetchException('HTTP ${response.statusCode}');
      }
      final bytes = await _readBytes(response);
      return _decode(bytes, response.headers.contentType?.charset);
    } on SefazFetchException {
      rethrow;
    } on SocketException {
      throw const _TransientFetchException('Network error reaching SEFAZ.');
    } on HttpException {
      // e.g. "Connection closed before full header was received" — the WAF
      // reset. Message omitted on purpose (it can contain the URL).
      throw const _TransientFetchException('Connection reset by SEFAZ.');
    } on TimeoutException {
      throw const _TransientFetchException('SEFAZ timed out.');
    } on Exception catch (e) {
      // Unknown, non-transient: report the type only, never the URL.
      throw SefazFetchException('Could not reach SEFAZ: ${e.runtimeType}');
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List> _readBytes(HttpClientResponse response) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  /// Decodes [bytes] using the response [charset] when it names a latin
  /// encoding; otherwise tries strict UTF-8 and falls back to latin1 if the
  /// bytes are not valid UTF-8 (SEFAZ-SP is UTF-8, but other pages may differ).
  String _decode(Uint8List bytes, String? charset) {
    final cs = charset?.toLowerCase();
    if (cs != null &&
        (cs.contains('latin') ||
            cs.contains('8859') ||
            cs.contains('1252'))) {
      return latin1.decode(bytes, allowInvalid: true);
    }
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes, allowInvalid: true);
    }
  }
}

/// Internal: a connection-level failure that is worth retrying. Never leaves
/// this file; [SefazHttpClient.fetch] turns the final one into a
/// [SefazFetchException].
class _TransientFetchException implements Exception {
  const _TransientFetchException(this.message);
  final String message;
}
