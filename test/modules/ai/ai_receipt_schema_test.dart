import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/ai/data/ai_receipt_schema.dart';

void main() {
  test('schema includes the receipt fields, items and the categories', () {
    final schema = buildReceiptSchema(['Comida', 'Limpeza']);
    final json = jsonEncode(schema.toJson());

    expect(json, contains('merchant'));
    expect(json, contains('items'));
    expect(json, contains('unit_price'));
    expect(json, contains('total_price'));
    // Unit enum.
    expect(json, contains('UN'));
    expect(json, contains('KG'));
    // Category enum = leaves + reserved.
    expect(json, contains('Comida'));
    expect(json, contains('Limpeza'));
    expect(json, contains('Sem categoria'));
  });

  test('allowedReceiptCategories adds the reserved category', () {
    expect(
      allowedReceiptCategories(['A', 'B']),
      {'A', 'B', 'Sem categoria'},
    );
  });
}
