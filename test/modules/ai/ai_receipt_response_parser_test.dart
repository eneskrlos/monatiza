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

  group('normalizeIssuedAt (T-22)', () {
    test('a date-only ISO becomes local midnight with -03:00', () {
      expect(normalizeIssuedAt('2026-12-11'), '2026-12-11T00:00:00-03:00');
    });

    test('a datetime without a zone gets -03:00', () {
      expect(
          normalizeIssuedAt('2026-12-11T09:17:46'), '2026-12-11T09:17:46-03:00');
    });

    test('a space between date and time is accepted', () {
      expect(
          normalizeIssuedAt('2026-12-11 09:17'), '2026-12-11T09:17:00-03:00');
    });

    test('a Brazilian dd/mm/aaaa date becomes ISO midnight', () {
      expect(normalizeIssuedAt('11/12/2026'), '2026-12-11T00:00:00-03:00');
    });

    test('a Brazilian date with a time keeps the time', () {
      expect(
          normalizeIssuedAt('11/12/2026 09:17'), '2026-12-11T09:17:00-03:00');
    });

    test('an ambiguous numeric date is read as dd/mm/aaaa', () {
      // 03/04/2026 -> day 3, month 4 (3 April), not 4 March.
      expect(normalizeIssuedAt('03/04/2026'), '2026-04-03T00:00:00-03:00');
    });

    test('an impossible Brazilian date is empty (not rolled over)', () {
      expect(normalizeIssuedAt('31/02/2026'), '');
    });

    test('an impossible ISO date is empty', () {
      expect(normalizeIssuedAt('2026-02-31'), '');
    });

    test('unparseable text is empty', () {
      expect(normalizeIssuedAt('ontem'), '');
      expect(normalizeIssuedAt('  '), '');
    });

    test('keeps a Z (UTC) zone', () {
      expect(normalizeIssuedAt('2026-12-11T09:17:46Z'), '2026-12-11T09:17:46Z');
    });
  });

  test('a response with only a date (no time) parses and can be saved', () {
    // Full flow (T-22): the model returns just the day; the receipt still has a
    // valid, parseable issued_at (midnight) so the review screen can save it.
    const json = '{"issued_at":"2026-12-11","total":1,"items":['
        '{"description":"X","quantity":1,"unit":"UN","unit_price":1,'
        '"total_price":1,"category":"Comida"}]}';
    final result = parseReceiptExtraction(json, allowed, usage);
    expect(result.issuedAt, '2026-12-11T00:00:00-03:00');
    // Parseable (the old bug produced "2026-12-11-03:00", which threw here).
    expect(() => DateTime.parse(result.issuedAt), returnsNormally);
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
