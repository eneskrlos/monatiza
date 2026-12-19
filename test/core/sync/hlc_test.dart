import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/hlc.dart';

void main() {
  final base = DateTime.utc(2026, 12, 11, 9, 17, 46);

  group('Hlc text format', () {
    test('toText pads physical to 15 digits and counter to 4 hex', () {
      const hlc = Hlc(physical: 1734567890123, counter: 42, nodeId: 'dev-1');
      expect(hlc.toText(), '001734567890123-002A-dev-1');
    });

    test('parse is the inverse of toText (nodeId may contain "-")', () {
      const hlc = Hlc(physical: 1734567890123, counter: 42, nodeId: 'a-b-c');
      expect(Hlc.parse(hlc.toText()), hlc);
    });

    test('parse rejects malformed text', () {
      expect(() => Hlc.parse('nonsense'), throwsA(isA<HlcException>()));
    });
  });

  group('Hlc.increment', () {
    test('never goes backwards: increments counter when wall time is not newer',
        () {
      final h0 = Hlc.initial('A', wallTime: base);
      final h1 = h0.increment(wallTime: base);
      expect(h1.physical, h0.physical);
      expect(h1.counter, 1);
      expect(h1.compareTo(h0) > 0, isTrue);

      // Even with an earlier wall clock it must not go back.
      final h2 = h1.increment(wallTime: base.subtract(const Duration(days: 1)));
      expect(h2.physical, h1.physical);
      expect(h2.counter, 2);
      expect(h2.compareTo(h1) > 0, isTrue);
    });

    test('advances physical and resets counter when wall time is newer', () {
      final h1 = Hlc.initial('A', wallTime: base).increment(wallTime: base);
      final later = base.add(const Duration(seconds: 1));
      final h2 = h1.increment(wallTime: later);
      expect(h2.physical, later.millisecondsSinceEpoch);
      expect(h2.counter, 0);
      expect(h2.compareTo(h1) > 0, isTrue);
    });

    test('throws when the counter would exceed 0xFFFF', () {
      final hMax = Hlc(physical: base.millisecondsSinceEpoch,
          counter: Hlc.maxCounter, nodeId: 'A');
      expect(() => hMax.increment(wallTime: base), throwsA(isA<HlcException>()));
    });
  });

  group('Hlc.receive', () {
    test('advances past a greater remote clock and keeps the local nodeId', () {
      final local = Hlc.initial('A', wallTime: base);
      final remote =
          Hlc(physical: local.physical + 5000, counter: 3, nodeId: 'B');

      final merged = local.receive(remote, wallTime: base);
      expect(merged.physical, remote.physical);
      expect(merged.counter, remote.counter + 1);
      expect(merged.nodeId, 'A');
      expect(merged.compareTo(remote) > 0, isTrue);
      expect(merged.compareTo(local) > 0, isTrue);
    });

    test('takes max counter + 1 when physical times tie', () {
      final local = Hlc.initial('A', wallTime: base);
      final remote = Hlc(physical: local.physical, counter: 7, nodeId: 'B');
      final merged = local.receive(remote, wallTime: base);
      expect(merged.physical, local.physical);
      expect(merged.counter, 8);
    });
  });

  group('Hlc.compareTo', () {
    test('orders by physical, then counter, then nodeId', () {
      const a = Hlc(physical: 100, counter: 0, nodeId: 'A');
      const b = Hlc(physical: 100, counter: 0, nodeId: 'B');
      const c = Hlc(physical: 100, counter: 1, nodeId: 'A');
      const d = Hlc(physical: 101, counter: 0, nodeId: 'A');
      expect(a.compareTo(b) < 0, isTrue);
      expect(a.compareTo(c) < 0, isTrue);
      expect(c.compareTo(d) < 0, isTrue);
    });
  });
}
