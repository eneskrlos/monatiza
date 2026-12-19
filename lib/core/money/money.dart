import 'package:intl/intl.dart';

/// Money helpers. Amounts are always integer cents (never double), in BRL.
/// Brazilian formatting: `.` groups thousands, `,` is the decimal separator,
/// and the `R$` symbol is followed by a non-breaking space (U+00A0), per intl's
/// pt_BR rules.
class Money {
  const Money._();

  static const String _locale = 'pt_BR';

  static final NumberFormat _decimal =
      NumberFormat.decimalPatternDigits(locale: _locale, decimalDigits: 2);

  static final NumberFormat _currency =
      NumberFormat.currency(locale: _locale, symbol: r'R$');

  /// Error thrown when a money string cannot be parsed.
  static Never _invalid(String input) =>
      throw FormatException('Invalid BRL amount: "$input".');

  /// Parses a Brazilian amount string into integer cents.
  ///
  /// Accepts an optional `R$`, surrounding spaces (including U+00A0), `.` as the
  /// thousands separator, `,` as the decimal separator, a leading `-`, and at
  /// most two decimal digits. Rejects anything else (including more than two
  /// decimals).
  static int parseToCents(String input) {
    var s = input
        .replaceAll('R\$', '')
        .replaceAll('\u00A0', '')
        .replaceAll(' ', '')
        .trim();
    if (s.isEmpty) _invalid(input);

    var negative = false;
    if (s.startsWith('-')) {
      negative = true;
      s = s.substring(1);
    }

    // Remove thousands separators, then validate: digits with an optional
    // comma followed by one or two decimals.
    final withoutThousands = s.replaceAll('.', '');
    if (!RegExp(r'^\d+(,\d{1,2})?$').hasMatch(withoutThousands)) {
      _invalid(input);
    }

    final parts = withoutThousands.split(',');
    final integerPart = int.parse(parts[0]);
    final decimalsText = parts.length == 2 ? parts[1].padRight(2, '0') : '00';
    final decimals = int.parse(decimalsText);

    final cents = integerPart * 100 + decimals;
    return negative ? -cents : cents;
  }

  /// Formats [cents] without the currency symbol, e.g. `12027` -> `120,27`.
  static String formatCents(int cents) => _decimal.format(cents / 100);

  /// Formats [cents] with the currency symbol, e.g. `123456` -> `R$ 1.234,56`
  /// (the space after `R$` is U+00A0).
  static String formatBrl(int cents) => _currency.format(cents / 100);
}
