import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/data/receipt_qr_reader.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_client.dart';

class FakeSefazClient implements SefazClient {
  FakeSefazClient({this.html, this.error});

  final String? html;
  final ReceiptReadException? error;
  String? lastUrl;

  @override
  Future<String> fetch(String url) async {
    lastUrl = url;
    if (error != null) throw error!;
    return html!;
  }
}

void main() {
  final html =
      File('test/modules/receipts/fixtures/nfce_sefaz_sp.html').readAsStringSync();

  test('fetches and parses a draft from the QR URL', () async {
    final client = FakeSefazClient(html: html);
    final reader = ReceiptQrReader(client: client);

    final draft = await reader.read(
      'https://www.nfce.fazenda.sp.gov.br'
      '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx?p=123',
    );

    expect(
      client.lastUrl,
      'https://www.nfce.fazenda.sp.gov.br'
      '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx?p=123',
    );
    expect(draft.items.length, 7);
    expect(draft.totalCents, 5331);
  });

  test('rewrites the short /qrcode URL before fetching (T-27)', () async {
    final client = FakeSefazClient(html: html);
    final reader = ReceiptQrReader(client: client);

    await reader.read('https://www.nfce.fazenda.sp.gov.br/qrcode?p=123');

    expect(
      client.lastUrl,
      'https://www.nfce.fazenda.sp.gov.br'
      '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx?p=123',
    );
  });

  test('propagates a fetch failure as a controlled error', () {
    final reader = ReceiptQrReader(
      client: FakeSefazClient(error: const SefazFetchException('offline')),
    );
    expect(
      () => reader.read('https://www.nfce.fazenda.sp.gov.br/qrcode?p=123'),
      throwsA(isA<SefazFetchException>()),
    );
  });

  test('rejects an empty QR code', () {
    final reader = ReceiptQrReader(client: FakeSefazClient(html: html));
    expect(() => reader.read('   '), throwsA(isA<InvalidQrException>()));
  });
}
