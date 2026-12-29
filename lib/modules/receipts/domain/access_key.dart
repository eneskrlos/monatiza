/// NFC-e access key helpers (RF-01, `dedup.md` / D-75, T-28).
///
/// A key has 44 characters: `[0-9]{6}[A-Z0-9]{12}[0-9]{26}`. Historically all
/// digits; since the NT Conjunta 2025.001 (alphanumeric CNPJ) the CNPJ part may
/// carry letters. Both cases share a single check-digit algorithm: module 11
/// over the first 43 characters, each character's value being `code - 48` (so
/// `'0'..'9'` → 0..9 and `'A'..'Z'` → 17..42), with weights 2..9 repeating from
/// right to left.
///
/// Sources (registered in `doc/diseno/dedup.md`):
///  - Module 11: SEFAZ-PR MOC and NFGas (Tabelas e Informações, §4.1).
///  - Char value `code - 48`: Receita Federal CNPJ alphanumeric DV manual.
///
/// PENDING: validate against a real alphanumeric key once one is available; the
/// alphanumeric path is only verified against invented examples so far.
abstract final class AccessKey {
  const AccessKey._();

  static final RegExp _nonAlnum = RegExp(r'[^0-9A-Z]');
  static final RegExp _pattern = RegExp(r'^[0-9]{6}[A-Z0-9]{12}[0-9]{26}$');

  /// Strips spaces and separators and upper-cases the rest. Does NOT map
  /// `O`→`0` or `I`→`1`: an ambiguous character is kept as read, so a wrong read
  /// surfaces as an invalid check digit instead of being silently "fixed".
  /// Returns null when nothing alphanumeric is left.
  static String? normalize(String? raw) {
    if (raw == null) return null;
    final out = raw.toUpperCase().replaceAll(_nonAlnum, '');
    return out.isEmpty ? null : out;
  }

  /// True when [raw], once normalized, is a 44-character key matching the
  /// pattern whose last character is the correct check digit.
  static bool isValid(String? raw) {
    final key = normalize(raw);
    if (key == null || key.length != 44) return false;
    if (!_pattern.hasMatch(key)) return false;
    final dv = key.codeUnitAt(43) - 48; // last position is always 0-9
    return checkDigit(key.substring(0, 43)) == dv;
  }

  /// Module-11 check digit of the first 43 characters. [first43] is assumed to
  /// be already normalized (upper-case alphanumeric).
  static int checkDigit(String first43) {
    var sum = 0;
    var weight = 2;
    for (var i = first43.length - 1; i >= 0; i--) {
      final value = first43.codeUnitAt(i) - 48;
      sum += value * weight;
      weight = weight == 9 ? 2 : weight + 1;
    }
    final remainder = sum % 11;
    return (remainder == 0 || remainder == 1) ? 0 : 11 - remainder;
  }

  /// The CNPJ embedded in the key: positions 7–20 (14 characters), normalized.
  /// Null when [raw] normalizes to fewer than 20 characters.
  static String? cnpjOf(String? raw) {
    final key = normalize(raw);
    if (key == null || key.length < 20) return null;
    return key.substring(6, 20);
  }
}
