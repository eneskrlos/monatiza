/// Date helpers. The database stores ISO 8601 strings *with* time zone offset
/// (SEFAZ receipts carry `-03:00`); the UI shows Brazilian dates `dd/mm/aaaa`.
///
/// The `dd/mm/aaaa` output is purely numeric, so it is built directly (no locale
/// data to initialize).
class BrDate {
  const BrDate._();

  static final RegExp _isoDatePrefix = RegExp(r'^(\d{4})-(\d{2})-(\d{2})');
  static final RegExp _hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

  /// Formats a [DateTime] as `dd/mm/aaaa`.
  static String formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString().padLeft(4, '0');
    return '$d/$m/$y';
  }

  /// Formats the calendar date written in an ISO 8601 [iso] string as
  /// `dd/mm/aaaa`, using the date as written (the offset is not converted, so
  /// a `-03:00` receipt keeps its own day).
  static String formatIsoDate(String iso) {
    final match = _isoDatePrefix.firstMatch(iso);
    if (match == null) {
      throw FormatException('Invalid ISO 8601 date: "$iso".');
    }
    return '${match.group(3)}/${match.group(2)}/${match.group(1)}';
  }

  /// Parses an ISO 8601 string into a [DateTime].
  static DateTime parseIso(String iso) => DateTime.parse(iso);

  /// Whether [iso] carries a time zone (an offset like `-03:00` or `Z`).
  static bool hasTimeZone(String iso) => _hasZone.hasMatch(iso);

  /// Returns [date]'s calendar day at local midnight as an ISO 8601 string with
  /// the device's UTC offset (e.g. `2026-12-19T00:00:00.000-03:00`). Used for
  /// the `issued_at` of a manual expense, which has no time of day (D-45).
  static String isoLocalMidnight(DateTime date) {
    final local = DateTime(date.year, date.month, date.day);
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final hh = offset.inHours.abs().toString().padLeft(2, '0');
    final mm = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    return '${local.toIso8601String()}$sign$hh:$mm';
  }
}
