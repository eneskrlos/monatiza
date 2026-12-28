import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/data/sefaz_http_client.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';

void main() {
  late HttpServer server;
  late String url;

  /// Starts a loopback server with [handler] and points [url] at it.
  Future<void> serve(Future<void> Function(HttpRequest) handler) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    url = 'http://${server.address.address}:${server.port}/x';
    server.listen((req) async {
      await handler(req);
    });
  }

  tearDown(() async {
    await server.close(force: true);
  });

  // No real delay between retries, so the retry tests stay fast.
  const client = SefazHttpClient(retryDelay: Duration.zero);

  test('decodes a UTF-8 response', () async {
    await serve((req) async {
      req.response
        ..headers.contentType = ContentType('text', 'html', charset: 'utf-8')
        ..add(utf8.encode('<p>café com pão</p>'));
      await req.response.close();
    });

    final body = await client.fetch(url);
    expect(body, contains('café com pão'));
  });

  test('decodes a latin-1 response using the header charset', () async {
    await serve((req) async {
      req.response
        ..headers.set(
          HttpHeaders.contentTypeHeader,
          'text/html; charset=iso-8859-1',
        )
        ..add(latin1.encode('<p>café com pão</p>'));
      await req.response.close();
    });

    final body = await client.fetch(url);
    expect(body, contains('café com pão'));
  });

  test('retries a transient connection reset, then succeeds', () async {
    var hits = 0;
    await serve((req) async {
      hits++;
      if (hits == 1) {
        // Abort the connection, like the SEFAZ WAF does intermittently.
        final socket = await req.response.detachSocket();
        socket.destroy();
      } else {
        req.response
          ..headers.contentType = ContentType('text', 'html', charset: 'utf-8')
          ..write('<p>ok</p>');
        await req.response.close();
      }
    });

    final body = await client.fetch(url);
    expect(body, contains('ok'));
    expect(hits, 2);
  });

  test('gives up after repeated transient failures (controlled error)',
      () async {
    var hits = 0;
    await serve((req) async {
      hits++;
      final socket = await req.response.detachSocket();
      socket.destroy();
    });

    await expectLater(
      client.fetch(url),
      throwsA(isA<SefazFetchException>()),
    );
    expect(hits, 3); // first try + 2 retries
  });

  test('does not retry a definite non-200 status', () async {
    var hits = 0;
    await serve((req) async {
      hits++;
      req.response.statusCode = HttpStatus.internalServerError;
      await req.response.close();
    });

    await expectLater(
      client.fetch(url),
      throwsA(isA<SefazFetchException>()),
    );
    expect(hits, 1);
  });
}
