import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/money/money.dart';

void main() {
  const nbsp = '\u00A0';

  group('Money.parseToCents', () {
    test('parses the basic case 120,27 -> 12027', () {
      expect(Money.parseToCents('120,27'), 12027);
    });

    test('parses thousands separators', () {
      expect(Money.parseToCents('1.234,56'), 123456);
    });

    test('accepts the R\$ symbol and a non-breaking space', () {
      expect(Money.parseToCents('R\$${nbsp}1.234,56'), 123456);
      expect(Money.parseToCents('R\$ 1.234,56'), 123456);
    });

    test('accepts no decimals and one decimal', () {
      expect(Money.parseToCents('120'), 12000);
      expect(Money.parseToCents('120,2'), 12020);
    });

    test('parses negative amounts (discounts)', () {
      expect(Money.parseToCents('-12,00'), -1200);
    });

    test('rejects more than two decimals', () {
      expect(() => Money.parseToCents('120,275'), throwsFormatException);
    });

    test('rejects non-numeric and empty input', () {
      expect(() => Money.parseToCents('abc'), throwsFormatException);
      expect(() => Money.parseToCents(''), throwsFormatException);
    });
  });

  group('Money formatting', () {
    test('formatCents 12027 -> 120,27', () {
      expect(Money.formatCents(12027), '120,27');
    });

    test('formatCents 123456 -> 1.234,56', () {
      expect(Money.formatCents(123456), '1.234,56');
    });

    test('formatBrl 123456 -> R\$ 1.234,56 (with non-breaking space)', () {
      expect(Money.formatBrl(123456), 'R\$${nbsp}1.234,56');
    });
  });
}
