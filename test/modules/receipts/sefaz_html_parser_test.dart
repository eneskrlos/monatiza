import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/time/br_date.dart';
import 'package:monatiza/modules/receipts/data/sefaz_html_parser.dart';
import 'package:monatiza/modules/receipts/domain/receipt_exceptions.dart';
import 'package:monatiza/modules/receipts/domain/receipt_ocr_parser.dart'
    show TotalSource;

void main() {
  final html =
      File('test/modules/receipts/fixtures/nfce_sefaz_sp.html').readAsStringSync();
  const parser = SefazHtmlParser();

  test('keeps letters in an alphanumeric access key (T-28)', () {
    // Swap the numeric key for an alphanumeric one (spaced, lower-case) and
    // confirm the parser no longer drops the letters; it normalizes instead.
    final alnum = html.replaceAll(
      '3526 1250 4728 5100 0105 6530 3000 1981 7810 0344 2529',
      '3526 1212 abc3 4501 de35 6500 1000 0000 0111 2345 6781',
    );
    final draft = parser.parse(alnum);
    expect(draft.accessKey, '35261212ABC34501DE35650010000000011123456781');
  });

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

  // ── Tolerancia (T-27) ──────────────────────────────────────────────────────

  String row({
    required String desc,
    required String code,
    required String qty,
    required String unit,
    required String unitPrice,
    required String total,
  }) =>
      '<tr>'
      '<td><span class="txtTit">$desc</span></td>'
      '<td class="RCod">(Código: $code)</td>'
      '<td class="Rqtd"><strong>Qtde.:</strong>$qty</td>'
      '<td class="RUN"><strong>UN:</strong>$unit</td>'
      '<td class="RvlUnit"><strong>Vl. Unit.:</strong>$unitPrice</td>'
      '<td class="valor">$total</td>'
      '</tr>';

  String page({required String rows, String? total}) =>
      '<html><body>'
      '<table id="tabResult">$rows</table>'
      '${total == null ? '' : '<span class="txtMax">$total</span>'}'
      '<p>Emissão: 16/12/2026 19:29:06</p>'
      '</body></html>';

  test('keeps an unreadable line flagged for review, without aborting', () {
    final html = page(
      rows: row(
            desc: 'BOM PRODUTO',
            code: '111',
            qty: '1',
            unit: 'UN',
            unitPrice: '10,00',
            total: '10,00',
          ) +
          row(
            desc: 'PRODUTO ILEGIVEL',
            code: '222',
            qty: '1',
            unit: 'UN',
            unitPrice: 'NaN',
            total: 'R\$ ?',
          ),
      total: '20,00',
    );

    final draft = parser.parse(html);

    expect(draft.items.length, 2);
    expect(draft.totalCents, 2000);
    expect(draft.totalRead, isTrue);

    final good = draft.items.first;
    expect(good.priceMissing, isFalse);
    expect(good.totalPriceCents, 1000);

    final bad = draft.items.last;
    expect(bad.description, 'PRODUTO ILEGIVEL');
    expect(bad.priceMissing, isTrue);
    expect(bad.totalSource, TotalSource.missing);
    expect(bad.unitPriceCents, 0);
    expect(bad.totalPriceCents, 0);
  });

  test('falls back to the sum of lines when the total cannot be read', () {
    final html = page(
      rows: row(
            desc: 'A',
            code: '1',
            qty: '1',
            unit: 'UN',
            unitPrice: '10,00',
            total: '10,00',
          ) +
          row(
            desc: 'B',
            code: '2',
            qty: '1',
            unit: 'UN',
            unitPrice: '5,00',
            total: '5,00',
          ),
      // no .txtMax
    );

    final draft = parser.parse(html);

    expect(draft.totalRead, isFalse);
    expect(draft.totalCents, 1500);
  });

  test('reports a "note unavailable" page distinctly', () {
    expect(
      () => parser.parse(
        '<html><body>Nota fiscal não localizada.</body></html>',
      ),
      throwsA(isA<ReceiptUnavailableException>()),
    );
  });
}
