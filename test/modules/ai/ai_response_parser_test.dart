import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/ai/data/ai_response_parser.dart';
import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';

void main() {
  final allowed = {'Comida', 'Cabelo', 'Sem categoria'};

  test('parses valid items and keeps the index', () {
    const json = '{"items":['
        '{"index":0,"category":"Comida","suggested_new_category":null},'
        '{"index":1,"category":"Sem categoria","suggested_new_category":"Pet"}'
        ']}';

    final result = parseCategorization(json, allowed);

    expect(result.length, 2);
    expect(result[0].index, 0);
    expect(result[0].category, 'Comida');
    expect(result[0].suggestedNewCategory, isNull);
    expect(result[1].index, 1);
    expect(result[1].category, 'Sem categoria');
    expect(result[1].suggestedNewCategory, 'Pet');
  });

  test('ignores a suggestion for a valid (non-reserved) category', () {
    const json =
        '{"items":[{"index":0,"category":"Comida","suggested_new_category":"X"}]}';
    final result = parseCategorization(json, allowed);
    expect(result.single.suggestedNewCategory, isNull);
  });

  test('rejects an unknown category', () {
    const json = '{"items":[{"index":0,"category":"Carro"}]}';
    expect(() => parseCategorization(json, allowed),
        throwsA(isA<AiInvalidResponseException>()));
  });

  test('rejects malformed JSON', () {
    expect(() => parseCategorization('not json', allowed),
        throwsA(isA<AiInvalidResponseException>()));
  });

  test('rejects a response without items', () {
    expect(() => parseCategorization('{"foo":1}', allowed),
        throwsA(isA<AiInvalidResponseException>()));
  });

  test('rejects an empty response', () {
    expect(() => parseCategorization('   ', allowed),
        throwsA(isA<AiInvalidResponseException>()));
  });
}
