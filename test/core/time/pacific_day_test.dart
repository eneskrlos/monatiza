import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/time/pacific_day.dart';

void main() {
  test('converts a UTC instant to the Pacific calendar day', () {
    // Noon UTC-8 on 2026-12-20 (December → PST, UTC-8) is 20:00 UTC.
    expect(pacificDay(DateTime.utc(2026, 12, 20, 20)), '2026-12-20');
  });

  test('crosses the day boundary going backwards (winter, PST = UTC-8)', () {
    // 03:00 UTC on 2026-12-20 is 19:00 on 2026-12-19 in Pacific.
    expect(pacificDay(DateTime.utc(2026, 12, 20, 3)), '2026-12-19');
  });

  test('handles daylight saving (summer, PDT = UTC-7)', () {
    // 06:00 UTC on 2026-07-15 is 23:00 on 2026-07-14 in Pacific (PDT, UTC-7).
    expect(pacificDay(DateTime.utc(2026, 7, 15, 6)), '2026-07-14');
    // 07:00 UTC the same day is 00:00 on 2026-07-15 in Pacific.
    expect(pacificDay(DateTime.utc(2026, 7, 15, 7)), '2026-07-15');
  });

  test('pads month and day to two digits', () {
    expect(pacificDay(DateTime.utc(2026, 1, 5, 20)), '2026-01-05');
  });
}
