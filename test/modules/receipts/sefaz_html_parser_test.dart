import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/receipts/data/sefaz_html_parser.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';

void main() {
  final html =
      File('test/modules/receipts/fixtures/nfce_sefaz_sp.html').readAsStringSync();
  const parser = SefazHtmlParser();

  test('parses the 7 items and the total from the SEFAZ fixture', () {
    final draft = parser.parse(html);

    expect(draft.items.length, 7);
    expect(draft.totalCents, 5331);
    expect(draft.merchant, 'Supermercado Shibata Jacarei Ltda');
    expect(draft.cnpj, '000.000.000-00');
    expect(draft.accessKey, '35261250472851000105653030001981781003442529');
    expect(draft.paymentMethod, 'Cartão de Débito');
    expect(draft.issuedAt, startsWith('2026-12-16T19:29:06'));
    expect(BrDate.hasTimeZone(draft.issuedAt), isTrue);

    final first = draft.items.first;
    expect(first.description, 'BANANA NANICA kg');
    expect(first.code, '239');
    expect(first.unit, 'KG');
    expect(first.quantity, closeTo(0.724, 1e-9));
    expect(first.unitPriceCents, 399);
    expect(first.totalPriceCents, 289);

    final last = draft.items.last;
    expect(last.description, 'UVA PRETA HONEY S/S 500g');
    expect(last.code, '103832');
    expect(last.unit, 'UN');
    expect(last.quantity, 1);
    expect(last.unitPriceCents, 1199);
    expect(last.totalPriceCents, 1199);
  });

  test('line totals sum to the receipt total', () {
    final draft = parser.parse(html);
    final sum = draft.items.fold<int>(0, (a, i) => a + i.totalPriceCents);
    expect(sum, draft.totalCents);
  });

  test('throws a controlled error on unexpected HTML', () {
    expect(
      () => parser.parse('<html><body>erro</body></html>'),
      throwsA(isA<SefazParseException>()),
    );
  });
}
