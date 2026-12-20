import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/ai/data/ai_error_mapper.dart';
import 'package:monatiza/modules/ai/domain/ai_exceptions.dart';

void main() {
  test('maps QuotaExceeded to AiQuotaExhaustedException', () {
    expect(mapAiError(QuotaExceeded('limit')),
        isA<AiQuotaExhaustedException>());
  });

  test('maps a server error to AiUnavailableException', () {
    expect(mapAiError(ServerException('500')), isA<AiUnavailableException>());
  });

  test('maps an unknown error to AiUnavailableException', () {
    expect(mapAiError(Exception('boom')), isA<AiUnavailableException>());
  });

  test('passes through an existing AiException', () {
    const original = AiInvalidResponseException();
    expect(mapAiError(original), same(original));
  });
}
