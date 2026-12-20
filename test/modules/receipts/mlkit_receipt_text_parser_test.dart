import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/data/mlkit_receipt_text_parser.dart';

void main() {
  const parser = MlKitReceiptTextParser();

  test('parses lines ending in a Brazilian money token', () {
    final items = parser.parse('ARROZ TIO JOAO 5KG 25,90\nFEIJAO 1KG 8,49');
    expect(items.length, 2);
    expect(items[0].description, 'ARROZ TIO JOAO 5KG');
    expect(items[0].unitPriceCents, 2590);
    expect(items[0].totalPriceCents, 2590);
    expect(items[0].quantity, 1);
    expect(items[0].unit, 'UN');
    expect(items[1].description, 'FEIJAO 1KG');
    expect(items[1].unitPriceCents, 849);
  });

  test('parses thousands separators', () {
    final items = parser.parse('TELEVISOR 1.234,56');
    expect(items.single.unitPriceCents, 123456);
  });

  test('skips noise lines (total, troco, cnpj, cpf, payment)', () {
    final items = parser.parse(
      'TOTAL 34,39\n'
      'TROCO 5,61\n'
      'CNPJ 12.345.678/0001-90\n'
      'CPF 123,45\n'
      'CARTAO 34,39\n'
      'ARROZ 25,90',
    );
    expect(items.length, 1);
    expect(items.single.description, 'ARROZ');
  });

  test('skips lines without a trailing money token', () {
    final items = parser.parse('CUPOM FISCAL\nOBRIGADO PELA PREFERENCIA');
    expect(items, isEmpty);
  });

  test('skips a money token with no description', () {
    final items = parser.parse('25,90');
    expect(items, isEmpty);
  });

  test('ignores blank lines', () {
    final items = parser.parse('\n\nARROZ 25,90\n\n');
    expect(items.length, 1);
  });
}
