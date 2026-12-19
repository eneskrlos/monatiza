import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/time/br_date.dart';

void main() {
  group('BrDate.formatIsoDate', () {
    test('keeps the calendar date as written, ignoring the offset', () {
      expect(
        BrDate.formatIsoDate('2026-12-11T09:17:46-03:00'),
        '11/12/2026',
      );
    });

    test('throws on a non-ISO string', () {
      expect(() => BrDate.formatIsoDate('nope'), throwsFormatException);
    });
  });

  group('BrDate.formatDate', () {
    test('formats a DateTime as dd/mm/aaaa', () {
      expect(BrDate.formatDate(DateTime(2026, 1, 5)), '05/01/2026');
    });
  });

  group('BrDate.hasTimeZone', () {
    test('detects a numeric offset and Z', () {
      expect(BrDate.hasTimeZone('2026-12-11T09:17:46-03:00'), isTrue);
      expect(BrDate.hasTimeZone('2026-12-11T09:17:46Z'), isTrue);
    });

    test('is false when there is no zone', () {
      expect(BrDate.hasTimeZone('2026-12-11T09:17:46'), isFalse);
    });
  });
}
