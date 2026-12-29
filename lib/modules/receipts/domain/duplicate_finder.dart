import 'package:monatiza/modules/receipts/domain/access_key.dart';

/// A receipt being compared for a possible duplicate (T-28, criterios 3/4/9).
///
/// For a manual expense ([isManual] true) the [name] is the single item's
/// description (its "comercio"); for a ticket it is the merchant. [issuedAt] is
/// the stored ISO 8601 string; a local midnight time means "no real time".
class DuplicateCandidate {
  const DuplicateCandidate({
    required this.totalCents,
    required this.issuedAt,
    required this.isManual,
    required this.hasKey,
    this.id,
    this.cnpj,
    this.name,
  });

  /// Null for the receipt being saved (not yet stored).
  final String? id;
  final String? cnpj;
  final String? name;
  final int totalCents;
  final String issuedAt;
  final bool isManual;

  /// Whether a (non-null) `access_key` is stored. Two keyed receipts never warn.
  final bool hasKey;
}

/// The chosen possible duplicate to show the user.
class PossibleDuplicate {
  const PossibleDuplicate({
    required this.totalCents,
    required this.issuedAt,
    required this.showTime,
    required this.moreCount,
    this.name,
  });

  final int totalCents;
  final String issuedAt;

  /// Whether the match has a real time (not local midnight), so the UI shows it.
  final bool showTime;

  /// Comercio/description to show; null/blank is omitted by the UI.
  final String? name;

  /// How many other matches exist besides this one ("e mais {n}").
  final int moreCount;
}

/// Finds a possible duplicate of a receipt among the already-stored ones
/// (T-28). Pure and deterministic: the same inputs give the same result in both
/// phones and when the sync repeats. Never merges — only flags for the user to
/// decide. Does NOT use NSU or card digits.
class DuplicateFinder {
  const DuplicateFinder();

  static const Duration window = Duration(minutes: 15);

  /// The closest match (by time) to [candidate] among [existing], or null when
  /// there is none. [existing] must already exclude deleted receipts.
  PossibleDuplicate? find(
    DuplicateCandidate candidate,
    List<DuplicateCandidate> existing,
  ) {
    final matches = existing.where((e) => _warns(candidate, e)).toList()
      ..sort((a, b) {
        final byTime = _absDiff(candidate.issuedAt, a.issuedAt)
            .compareTo(_absDiff(candidate.issuedAt, b.issuedAt));
        if (byTime != 0) return byTime;
        return (a.id ?? '').compareTo(b.id ?? ''); // deterministic tie-break
      });
    if (matches.isEmpty) return null;
    final best = matches.first;
    final name = (best.name != null && best.name!.trim().isNotEmpty)
        ? best.name!.trim()
        : null;
    return PossibleDuplicate(
      totalCents: candidate.totalCents,
      issuedAt: best.issuedAt,
      showTime: _hasRealTime(best.issuedAt),
      name: name,
      moreCount: matches.length - 1,
    );
  }

  /// Whether [n] (the new receipt) and [e] (a stored one) are a possible
  /// duplicate. See the table in `doc/diseno/dedup.md` (§7) / D-75.
  bool _warns(DuplicateCandidate n, DuplicateCandidate e) {
    if (e.id != null && e.id == n.id) return false; // never itself
    if (n.totalCents != e.totalCents) return false; // total always exact
    if (n.hasKey && e.hasKey) return false; // two valid keys never warn

    if (n.isManual || e.isManual) {
      if (n.isManual && e.isManual) {
        // Two manual expenses: same normalized description + same local day.
        return _comercioMatch(n, e) && _sameLocalDay(n.issuedAt, e.issuedAt);
      }
      // Manual expense vs ticket (either direction, with or without key): same
      // local day, even if name and time differ.
      return _sameLocalDay(n.issuedAt, e.issuedAt);
    }

    // Two tickets.
    if (_comercioMatch(n, e)) return _closeTime(n, e);
    // Comercio differs: voucher + NFC-e only when exactly one has a key.
    if (n.hasKey ^ e.hasKey) return _closeTime(n, e);
    return false;
  }

  /// Comercio: by CNPJ when both have it (punctuation stripped, letters kept);
  /// otherwise by normalized name (lower-case, no accents). Needs both sides.
  bool _comercioMatch(DuplicateCandidate n, DuplicateCandidate e) {
    final nc = AccessKey.normalize(n.cnpj);
    final ec = AccessKey.normalize(e.cnpj);
    if (nc != null && ec != null) return nc == ec;
    final nn = _normName(n.name);
    final en = _normName(e.name);
    if (nn != null && en != null) return nn == en;
    return false;
  }

  /// Close in time: within [window] (inclusive) when both have a real time —
  /// which also works across midnight, since it compares instants, not days —
  /// otherwise same local day.
  bool _closeTime(DuplicateCandidate n, DuplicateCandidate e) {
    if (_hasRealTime(n.issuedAt) && _hasRealTime(e.issuedAt)) {
      return _absDiff(n.issuedAt, e.issuedAt) <= window;
    }
    return _sameLocalDay(n.issuedAt, e.issuedAt);
  }

  /// Absolute distance between the two instants (offset-aware), so the 15-minute
  /// window is correct even across midnight.
  Duration _absDiff(String a, String b) =>
      DateTime.parse(a).difference(DateTime.parse(b)).abs();

  static final RegExp _dayRe = RegExp(r'^(\d{4}-\d{2}-\d{2})');
  static final RegExp _timeRe = RegExp(r'T(\d{2}):(\d{2}):(\d{2})');

  /// The calendar day as written in the string's own (local) wall clock —
  /// **not** UTC — so it does not depend on the device/test time zone. In this
  /// app `issued_at` is always written in Brazil local time (-03:00).
  String _localDay(String iso) => _dayRe.firstMatch(iso)?.group(1) ?? iso;

  bool _sameLocalDay(String a, String b) => _localDay(a) == _localDay(b);

  /// A wall-clock midnight (00:00:00) means the receipt has no real time of day
  /// (a manual expense uses local midnight). Read from the string as written.
  bool _hasRealTime(String iso) {
    final m = _timeRe.firstMatch(iso);
    if (m == null) return false;
    return !(m.group(1) == '00' && m.group(2) == '00' && m.group(3) == '00');
  }

  static final RegExp _spaces = RegExp(r'\s+');

  String? _normName(String? raw) {
    if (raw == null) return null;
    final lowered = raw.toLowerCase().trim();
    final buffer = StringBuffer();
    for (final rune in lowered.runes) {
      buffer.write(_stripAccent(String.fromCharCode(rune)));
    }
    final out = buffer.toString().replaceAll(_spaces, ' ').trim();
    return out.isEmpty ? null : out;
  }

  static const Map<String, String> _accents = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };

  String _stripAccent(String ch) => _accents[ch] ?? ch;
}
