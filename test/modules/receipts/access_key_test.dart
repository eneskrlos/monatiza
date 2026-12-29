import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/domain/access_key.dart';

void main() {
  // Invented keys (last digit is the check digit), approved by Ernes for T-28.
  // Two families: alphanumeric CNPJ and numeric CNPJ; the "resto 0/1" cases both
  // yield check digit 0.
  const validKeys = <String, String>{
    'alnum valid': '35261212ABC34501DE35650010000000011123456781',
    'alnum remainder 0': '35261212ABC34501DE35650010000000051123456780',
    'alnum remainder 1': '35261212ABC34501DE35650010000000091123456780',
    'numeric remainder 0': '35261211222333000181650010000000011123456780',
    'numeric remainder 1': '35261211222333000181650010000000051123456780',
  };

  group('AccessKey.isValid', () {
    validKeys.forEach((name, key) {
      test('accepts $name', () {
        expect(AccessKey.isValid(key), isTrue);
      });

      test('rejects $name with the check digit changed', () {
        final last = key.codeUnitAt(43) - 48;
        final wrong = (last + 1) % 10; // any different digit
        final tampered = '${key.substring(0, 43)}$wrong';
        expect(AccessKey.isValid(tampered), isFalse);
      });
    });

    test('rejects a 43-character key (too short)', () {
      expect(AccessKey.isValid('3526121122233300018165001000000001112345678'),
          isFalse);
    });

    test('rejects a letter in the numeric tail (pattern violation)', () {
      // The trailing 26 characters must be digits; a letter there is invalid.
      expect(
        AccessKey.isValid('35261211222333000181650010000000011123456A80'),
        isFalse,
      );
    });

    test('null / blank are not valid', () {
      expect(AccessKey.isValid(null), isFalse);
      expect(AccessKey.isValid('   '), isFalse);
    });
  });

  group('AccessKey.normalize', () {
    test('strips spaces and separators and keeps letters, upper-cased', () {
      const spaced = '3526 1212 ABC3 4501 DE35 6500 1000 0000 0111 2345 6781';
      expect(AccessKey.normalize(spaced), validKeys['alnum valid']);
      expect(
        AccessKey.normalize('35261212abc34501de35650010000000011123456781'),
        validKeys['alnum valid'],
      );
      expect(AccessKey.isValid(spaced), isTrue);
    });

    test('does NOT map O to 0 or I to 1', () {
      // The letters survive as letters; they are not turned into digits.
      expect(AccessKey.normalize('oi OI 0 1'), 'OIOI01');
    });

    test('returns null when nothing alphanumeric is left', () {
      expect(AccessKey.normalize('   -/.  '), isNull);
      expect(AccessKey.normalize(null), isNull);
    });
  });

  group('AccessKey.checkDigit', () {
    test('remainder 0 or 1 yields 0', () {
      expect(AccessKey.checkDigit(validKeys['alnum remainder 0']!.substring(0, 43)), 0);
      expect(AccessKey.checkDigit(validKeys['alnum remainder 1']!.substring(0, 43)), 0);
    });

    test('matches the embedded check digit of every valid key', () {
      for (final key in validKeys.values) {
        expect(AccessKey.checkDigit(key.substring(0, 43)), key.codeUnitAt(43) - 48);
      }
    });
  });

  group('AccessKey.cnpjOf', () {
    test('reads positions 7-20 (14 characters), keeping letters', () {
      expect(AccessKey.cnpjOf(validKeys['alnum valid']), '12ABC34501DE35');
      expect(AccessKey.cnpjOf(validKeys['numeric remainder 0']),
          '11222333000181');
    });

    test('null when too short', () {
      expect(AccessKey.cnpjOf('3526121122'), isNull);
      expect(AccessKey.cnpjOf(null), isNull);
    });
  });
}
