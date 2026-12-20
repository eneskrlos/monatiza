import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Calendar day in US Pacific time (`America/Los_Angeles`), as `YYYY-MM-DD`.
///
/// The Gemini free-tier daily quota resets at midnight Pacific (D-59), so both
/// the usage records and the counter use the Pacific day — not the device's
/// local day. The `timezone` package (D-61) handles daylight saving (PST/PDT),
/// which a fixed UTC offset would get wrong all summer.
String pacificDay(DateTime instant) {
  _ensureInitialized();
  final local = tz.TZDateTime.from(instant, _pacific);
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

bool _initialized = false;
late tz.Location _pacific;

void _ensureInitialized() {
  if (_initialized) return;
  tzdata.initializeTimeZones();
  _pacific = tz.getLocation('America/Los_Angeles');
  _initialized = true;
}
