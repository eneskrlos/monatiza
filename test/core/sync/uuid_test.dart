import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/uuid.dart';

void main() {
  final v4 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('generateUuid returns a valid v4 UUID', () {
    expect(generateUuid(), matches(v4));
  });

  test('generateUuid returns distinct values', () {
    expect(generateUuid(), isNot(generateUuid()));
  });
}
