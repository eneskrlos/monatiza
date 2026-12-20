import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/ai/data/ai_schema.dart';

void main() {
  test('schema sends the active leaf categories plus Sem categoria', () {
    final schema = buildCategorizationSchema(['Comida', 'Cabelo']);
    final json = jsonEncode(schema.toJson());

    expect(json, contains('Comida'));
    expect(json, contains('Cabelo'));
    expect(json, contains('Sem categoria'));
    expect(json, contains('index'));
    expect(json, contains('suggested_new_category'));
  });

  test('allowedCategories adds the reserved category', () {
    expect(allowedCategories(['A', 'B']), {'A', 'B', 'Sem categoria'});
  });
}
