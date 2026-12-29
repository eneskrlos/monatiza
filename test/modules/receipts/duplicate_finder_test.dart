import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/receipts/domain/duplicate_finder.dart';

void main() {
  const finder = DuplicateFinder();

  DuplicateCandidate ticket({
    String? id,
    String? cnpj,
    String? name,
    int total = 1000,
    required String at,
    bool hasKey = false,
  }) =>
      DuplicateCandidate(
        id: id,
        cnpj: cnpj,
        name: name,
        totalCents: total,
        issuedAt: at,
        isManual: false,
        hasKey: hasKey,
      );

  DuplicateCandidate manual({
    String? id,
    String? name,
    int total = 1000,
    required String day, // yyyy-mm-dd, stored as local midnight
  }) =>
      DuplicateCandidate(
        id: id,
        name: name,
        totalCents: total,
        issuedAt: '${day}T00:00:00.000-03:00',
        isManual: true,
        hasKey: false,
      );

  bool warns(DuplicateCandidate n, List<DuplicateCandidate> e) =>
      finder.find(n, e) != null;

  group('two tickets, comercio matches', () {
    test('within the window warns; by CNPJ', () {
      final n = ticket(cnpj: '11.222.333/0001-81', at: '2026-12-20T10:00:00-03:00');
      final e = ticket(id: 'a', cnpj: '11222333000181', at: '2026-12-20T10:10:00-03:00');
      expect(warns(n, [e]), isTrue);
    });

    test('by normalized name (no CNPJ), ignoring case and accents', () {
      final n = ticket(name: 'Padaria Céu', at: '2026-12-20T10:00:00-03:00');
      final e = ticket(id: 'a', name: 'padaria ceu', at: '2026-12-20T10:05:00-03:00');
      expect(warns(n, [e]), isTrue);
    });

    test('exactly 15 min warns (inclusive), 16 min does not', () {
      final n = ticket(cnpj: 'A1', at: '2026-12-20T10:00:00-03:00');
      final e15 = ticket(id: 'a', cnpj: 'A1', at: '2026-12-20T10:15:00-03:00');
      final e16 = ticket(id: 'b', cnpj: 'A1', at: '2026-12-20T10:16:00-03:00');
      expect(warns(n, [e15]), isTrue);
      expect(warns(n, [e16]), isFalse);
    });

    test('the 15-min window works across midnight (point 1)', () {
      final n = ticket(cnpj: 'A1', at: '2026-12-21T00:05:00-03:00');
      final e = ticket(id: 'a', cnpj: 'A1', at: '2026-12-20T23:55:00-03:00');
      expect(warns(n, [e]), isTrue); // 10 min apart, different calendar days
    });
  });

  group('two tickets, comercio differs', () {
    test('no warning when neither has a fiscal key', () {
      final n = ticket(cnpj: 'A1', at: '2026-12-20T10:00:00-03:00');
      final e = ticket(id: 'a', cnpj: 'B2', at: '2026-12-20T10:05:00-03:00');
      expect(warns(n, [e]), isFalse);
    });

    test('voucher + NFC-e: exactly one has a key → warns in the window', () {
      final n = ticket(cnpj: 'A1', at: '2026-12-20T10:00:00-03:00', hasKey: true);
      final e = ticket(id: 'a', cnpj: 'B2', at: '2026-12-20T10:05:00-03:00');
      expect(warns(n, [e]), isTrue);
    });

    test('voucher + NFC-e with no real time in one → compares by day (point 2)', () {
      final n = ticket(cnpj: 'A1', at: '2026-12-20T10:00:00-03:00', hasKey: true);
      // Keyless, different comercio, midnight (no real time) same day.
      final e = ticket(id: 'a', cnpj: 'B2', at: '2026-12-20T00:00:00-03:00');
      expect(warns(n, [e]), isTrue);
      final other = ticket(id: 'b', cnpj: 'B2', at: '2026-12-19T00:00:00-03:00');
      expect(warns(n, [other]), isFalse); // different day
    });

    test('two valid (different) keys never warn', () {
      final n = ticket(cnpj: 'A1', at: '2026-12-20T10:00:00-03:00', hasKey: true);
      final e = ticket(id: 'a', cnpj: 'A1', at: '2026-12-20T10:05:00-03:00', hasKey: true);
      expect(warns(n, [e]), isFalse);
    });
  });

  group('manual expenses', () {
    test('two manuals: same description + same day warn', () {
      final n = manual(name: 'Almoço', day: '2026-12-20');
      final e = manual(id: 'a', name: 'almoco', day: '2026-12-20');
      expect(warns(n, [e]), isTrue);
    });

    test('two manuals: different description do not warn', () {
      final n = manual(name: 'Almoço', day: '2026-12-20');
      final e = manual(id: 'a', name: 'Jantar', day: '2026-12-20');
      expect(warns(n, [e]), isFalse);
    });

    test('two manuals: same description, different day do not warn', () {
      final n = manual(name: 'Almoço', day: '2026-12-20');
      final e = manual(id: 'a', name: 'Almoço', day: '2026-12-19');
      expect(warns(n, [e]), isFalse);
    });

    test('manual vs ticket: same total + same day warn (name/time differ)', () {
      final n = manual(name: 'Qualquer', day: '2026-12-20');
      final e = ticket(id: 'a', name: 'Loja X', at: '2026-12-20T15:00:00-03:00');
      expect(warns(n, [e]), isTrue);
      // And the reverse direction (ticket being saved, manual stored).
      expect(warns(e, [n]), isTrue);
    });

    test('manual vs ticket: different day does not warn', () {
      final n = manual(day: '2026-12-20');
      final e = ticket(id: 'a', at: '2026-12-19T15:00:00-03:00');
      expect(warns(n, [e]), isFalse);
    });
  });

  test('same day is local, not UTC (point 3)', () {
    // Local -03:00 day is 2026-12-20 for both; in UTC they fall on different
    // days (manual 2026-12-20T03:00Z, ticket 2026-12-21T02:00Z).
    final n = manual(day: '2026-12-20');
    final e = ticket(id: 'a', at: '2026-12-20T23:00:00-03:00');
    expect(warns(n, [e]), isTrue);
  });

  test('a different total never warns', () {
    final n = ticket(cnpj: 'A1', total: 1000, at: '2026-12-20T10:00:00-03:00');
    final e = ticket(id: 'a', cnpj: 'A1', total: 1001, at: '2026-12-20T10:05:00-03:00');
    expect(warns(n, [e]), isFalse);
  });

  test('picks the closest match and counts the rest (e mais n)', () {
    final n = ticket(cnpj: 'A1', at: '2026-12-20T10:00:00-03:00');
    final far = ticket(id: 'far', cnpj: 'A1', name: 'Longe', at: '2026-12-20T10:12:00-03:00');
    final near = ticket(id: 'near', cnpj: 'A1', name: 'Perto', at: '2026-12-20T10:03:00-03:00');
    final result = finder.find(n, [far, near]);
    expect(result, isNotNull);
    expect(result!.name, 'Perto');
    expect(result.moreCount, 1);
    expect(result.showTime, isTrue);
  });

  test('a manual match reports no real time (00:00 never shown)', () {
    final n = manual(name: 'Almoço', day: '2026-12-20');
    final e = manual(id: 'a', name: 'Almoço', day: '2026-12-20');
    final result = finder.find(n, [e]);
    expect(result, isNotNull);
    expect(result!.showTime, isFalse);
  });
}
