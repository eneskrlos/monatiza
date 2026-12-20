import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/ai/data/ai_receipt_response_parser.dart';
import 'package:monatiza/modules/ai/domain/ai_categorizer.dart' show AiUsage;
import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';

void main() {
  final allowed = {'Comida', 'Limpeza', 'Sem categoria'};
  const usage = AiUsage(inputTokens: 10, outputTokens: 20);

  test('parses the receipt fields and converts reais to cents with round()',
      () {
    const json = '{'
        '"merchant":"Shibata","cnpj":"50.472.851/0001-05",'
        '"access_key":"","currency":"BRL","payment_method":"Cartão de Débito",'
        '"issued_at":"2026-12-11T09:17:46","total":120.27,"items":['
        '{"code":"7891150020689","description":"L.ROUPA OMO","quantity":1,'
        '"unit":"UN","unit_price":42.99,"total_price":42.99,'
        '"category":"Limpeza","suggested_new_category":null},'
        '{"code":"354","description":"TOMATE ITALIANO","quantity":0.996,'
        '"unit":"KG","unit_price":19.99,"total_price":19.91,'
        '"category":"Comida","suggested_new_category":null}'
        ']}';

    final result = parseReceiptExtraction(json, allowed, usage);

    expect(result.merchant, 'Shibata');
    expect(result.cnpj, '50.472.851/0001-05');
    expect(result.accessKey, isNull); // empty string -> null
    expect(result.paymentMethod, 'Cartão de Débito');
    expect(result.totalCents, 12027);
    expect(result.usage.inputTokens, 10);
    expect(result.usage.outputTokens, 20);

    expect(result.items.length, 2);
    expect(result.items[0].totalPriceCents, 4299); // 42.99 -> round()
    expect(result.items[0].unitPriceCents, 4299);
    expect(result.items[0].unit, 'UN');
    expect(result.items[0].category, 'Limpeza');
    expect(result.items[1].quantity, closeTo(0.996, 1e-9));
    expect(result.items[1].totalPriceCents, 1991); // 19.91 -> round()
    expect(result.items[1].code, '354');
  });

  test('rounds half-cent amounts to the nearest cent', () {
    const json = '{"issued_at":"2026-01-01T00:00:00","total":0.015,"items":['
        '{"description":"X","quantity":1,"unit":"UN","unit_price":0.015,'
        '"total_price":0.015,"category":"Comida"}]}';
    final result = parseReceiptExtraction(json, allowed, usage);
    // 0.015 * 100 = 1.5 -> round() = 2.
    expect(result.totalCents, 2);
    expect(result.items.single.totalPriceCents, 2);
  });

  test('appends the -03:00 offset when the date has no timezone', () {
    const json = '{"issued_at":"2026-12-11T09:17:46","total":1,"items":['
        '{"description":"X","quantity":1,"unit":"UN","unit_price":1,'
        '"total_price":1,"category":"Comida"}]}';
    final result = parseReceiptExtraction(json, allowed, usage);
    expect(result.issuedAt, '2026-12-11T09:17:46-03:00');
  });

  test('keeps an existing timezone offset', () {
    const json = '{"issued_at":"2026-12-11T09:17:46-02:00","total":1,"items":['
        '{"description":"X","quantity":1,"unit":"UN","unit_price":1,'
        '"total_price":1,"category":"Comida"}]}';
    final result = parseReceiptExtraction(json, allowed, usage);
    expect(result.issuedAt, '2026-12-11T09:17:46-02:00');
  });

  test('keeps a negative line (discount)', () {
    const json = '{"issued_at":"2026-01-01T00:00:00","total":-1.5,"items":['
        '{"description":"Desconto","quantity":1,"unit":"UN","unit_price":-1.5,'
        '"total_price":-1.5,"category":"Comida"}]}';
    final result = parseReceiptExtraction(json, allowed, usage);
    expect(result.items.single.totalPriceCents, -150);
  });

  test('keeps a suggestion only for the reserved category', () {
    const json = '{"issued_at":"2026-01-01T00:00:00","total":2,"items":['
        '{"description":"A","quantity":1,"unit":"UN","unit_price":1,'
        '"total_price":1,"category":"Comida","suggested_new_category":"X"},'
        '{"description":"B","quantity":1,"unit":"UN","unit_price":1,'
        '"total_price":1,"category":"Sem categoria","suggested_new_category":"Pet"}'
        ']}';
    final result = parseReceiptExtraction(json, allowed, usage);
    expect(result.items[0].suggestedNewCategory, isNull);
    expect(result.items[1].suggestedNewCategory, 'Pet');
  });

  test('rejects an unknown category', () {
    const json = '{"issued_at":"2026-01-01T00:00:00","total":1,"items":['
        '{"description":"X","quantity":1,"unit":"UN","unit_price":1,'
        '"total_price":1,"category":"Carro"}]}';
    expect(() => parseReceiptExtraction(json, allowed, usage),
        throwsA(isA<AiInvalidResponseException>()));
  });

  test('rejects an unknown unit', () {
    const json = '{"issued_at":"2026-01-01T00:00:00","total":1,"items":['
        '{"description":"X","quantity":1,"unit":"DZ","unit_price":1,'
        '"total_price":1,"category":"Comida"}]}';
    expect(() => parseReceiptExtraction(json, allowed, usage),
        throwsA(isA<AiInvalidResponseException>()));
  });

  test('rejects malformed JSON', () {
    expect(() => parseReceiptExtraction('not json', allowed, usage),
        throwsA(isA<AiInvalidResponseException>()));
  });

  test('rejects a response without items', () {
    expect(() => parseReceiptExtraction('{"total":1}', allowed, usage),
        throwsA(isA<AiInvalidResponseException>()));
  });

  test('rejects a response without a total', () {
    const json = '{"issued_at":"2026-01-01T00:00:00","items":[]}';
    expect(() => parseReceiptExtraction(json, allowed, usage),
        throwsA(isA<AiInvalidResponseException>()));
  });
}
