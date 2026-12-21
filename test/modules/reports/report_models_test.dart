import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/reports/domain/report_models.dart';

void main() {
  group('DateRange.month', () {
    test('spans the whole calendar month', () {
      final r = DateRange.month(DateTime(2026, 12, 15));
      expect(r.start, DateTime(2026, 12));
      expect(r.end, DateTime(2026, 12, 31));
    });

    test('handles February (28 days)', () {
      final r = DateRange.month(DateTime(2026, 2, 10));
      expect(r.start, DateTime(2026, 2));
      expect(r.end, DateTime(2026, 2, 28));
    });

    test('handles a leap February (29 days)', () {
      final r = DateRange.month(DateTime(2028, 2, 1));
      expect(r.end, DateTime(2028, 2, 29));
    });

    test('equality is by value', () {
      expect(
        DateRange.month(DateTime(2026, 12, 1)),
        DateRange.month(DateTime(2026, 12, 31)),
      );
    });
  });
}
