import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/sefaz_endpoints.dart';

void main() {
  // Fake, masked `p` values — never real access keys (digits→9, hash→A).
  const pV2 =
      '99999999999999999999999999999999999999999999|2|1|999|AAAAAAAA';
  const pV3 = '99999999999999999999999999999999999999999999|3|1';

  group('SefazEndpoints.resolve — SP normalization', () {
    test('rewrites the short /qrcode path to the full consultation page', () {
      final uri = SefazEndpoints.resolve(
        'https://www.nfce.fazenda.sp.gov.br/qrcode?p=$pV2',
      );
      expect(uri.scheme, 'https');
      expect(uri.host, 'www.nfce.fazenda.sp.gov.br');
      expect(uri.path, '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx');
    });

    test('keeps the full consultation path unchanged (Shibata style)', () {
      final uri = SefazEndpoints.resolve(
        'https://www.nfce.fazenda.sp.gov.br'
        '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx?p=$pV2',
      );
      expect(uri.path, '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx');
    });

    test('upgrades http to https', () {
      final uri = SefazEndpoints.resolve(
        'http://www.nfce.fazenda.sp.gov.br/qrcode?p=$pV3',
      );
      expect(uri.scheme, 'https');
      expect(uri.path, '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx');
    });

    test('preserves the p value for both v2 and v3 QR codes', () {
      for (final p in <String>[pV2, pV3]) {
        final uri = SefazEndpoints.resolve(
          'https://www.nfce.fazenda.sp.gov.br/qrcode?p=$p',
        );
        expect(uri.queryParameters['p'], p);
      }
    });

    test('matches the short path ignoring case and a trailing slash', () {
      for (final path in <String>['/QRCode', '/qrcode/']) {
        final uri = SefazEndpoints.resolve(
          'https://www.nfce.fazenda.sp.gov.br$path?p=$pV2',
        );
        expect(uri.path, '/NFCeConsultaPublica/Paginas/ConsultaQRCode.aspx');
      }
    });
  });

  group('SefazEndpoints.resolve — rejections', () {
    test('rejects a host from an unsupported state, carrying the host', () {
      expect(
        () => SefazEndpoints.resolve(
          'https://www.nfce.fazenda.rj.gov.br/qrcode?p=$pV2',
        ),
        throwsA(
          isA<UnsupportedStateException>()
              .having((e) => e.host, 'host', 'www.nfce.fazenda.rj.gov.br'),
        ),
      );
    });

    test('rejects a spoofed host that only contains the official one', () {
      expect(
        () => SefazEndpoints.resolve(
          'https://www.nfce.fazenda.sp.gov.br.evil.example/qrcode?p=$pV2',
        ),
        throwsA(isA<UnsupportedStateException>()),
      );
    });

    test('rejects a value that is not a URL', () {
      expect(
        () => SefazEndpoints.resolve('not a url'),
        throwsA(isA<InvalidQrException>()),
      );
    });

    test('rejects an empty QR', () {
      expect(
        () => SefazEndpoints.resolve('   '),
        throwsA(isA<InvalidQrException>()),
      );
    });

    test('rejects a URL without a host', () {
      expect(
        () => SefazEndpoints.resolve('file:///etc/hosts'),
        throwsA(isA<InvalidQrException>()),
      );
    });
  });
}
