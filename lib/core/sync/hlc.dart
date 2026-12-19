/// Hybrid Logical Clock (HLC).
///
/// Used for the `updated_at` column of every synced row (doc/plan.md section 5,
/// glossary in doc/memory.md). An HLC never goes backwards and advances when it
/// receives a greater one, giving a total order across the two phones.
///
/// Text format (sortable lexicographically = chronologically):
///   `<physical>-<counter>-<nodeId>`
///   * physical: milliseconds since epoch (UTC), zero-padded to 15 digits
///   * counter : 0..0xFFFF, 4 upper-case hex digits
///   * nodeId  : the device id (a UUID, which itself contains '-')
library;

/// Error thrown when an HLC cannot advance or be parsed.
class HlcException implements Exception {
  HlcException(this.message);

  final String message;

  @override
  String toString() => 'HlcException: $message';
}

/// An immutable Hybrid Logical Clock value.
class Hlc implements Comparable<Hlc> {
  const Hlc({
    required this.physical,
    required this.counter,
    required this.nodeId,
  });

  /// Creates the initial clock for [nodeId] at [wallTime] (defaults to now).
  factory Hlc.initial(String nodeId, {DateTime? wallTime}) => Hlc(
        physical: _wallMillis(wallTime),
        counter: 0,
        nodeId: nodeId,
      );

  /// Parses the text produced by [toText].
  factory Hlc.parse(String text) {
    // physical is fixed at 15 chars and counter at 4, so the split is
    // unambiguous even though nodeId (a UUID) contains '-'.
    if (text.length < _physicalDigits + 1 + 4 + 1 + 1 ||
        text[_physicalDigits] != '-' ||
        text[_physicalDigits + 1 + 4] != '-') {
      throw HlcException('Invalid HLC text: "$text".');
    }
    final physicalPart = text.substring(0, _physicalDigits);
    final counterPart = text.substring(_physicalDigits + 1, _physicalDigits + 1 + 4);
    final nodeId = text.substring(_physicalDigits + 1 + 4 + 1);

    final physical = int.tryParse(physicalPart);
    final counter = int.tryParse(counterPart, radix: 16);
    if (physical == null || counter == null || nodeId.isEmpty) {
      throw HlcException('Invalid HLC text: "$text".');
    }
    _checkCounter(counter);
    return Hlc(physical: physical, counter: counter, nodeId: nodeId);
  }

  /// Milliseconds since epoch (UTC) of the physical clock.
  final int physical;

  /// Logical counter, 0..[maxCounter].
  final int counter;

  /// Id of the device that produced this timestamp.
  final String nodeId;

  /// Highest value the counter may reach before an [HlcException] is thrown.
  static const int maxCounter = 0xFFFF;

  static const int _physicalDigits = 15;

  /// Returns a new HLC for a local event, strictly greater than this one.
  Hlc increment({DateTime? wallTime}) {
    final wall = _wallMillis(wallTime);
    final newPhysical = physical > wall ? physical : wall;
    final newCounter = newPhysical == physical ? counter + 1 : 0;
    _checkCounter(newCounter);
    return Hlc(physical: newPhysical, counter: newCounter, nodeId: nodeId);
  }

  /// Merges a [remote] HLC on receive. Keeps this node's [nodeId]; the result
  /// is strictly greater than both this clock and [remote].
  Hlc receive(Hlc remote, {DateTime? wallTime}) {
    final wall = _wallMillis(wallTime);
    final newPhysical = _max3(physical, remote.physical, wall);

    final int newCounter;
    if (newPhysical == physical && newPhysical == remote.physical) {
      newCounter = (counter > remote.counter ? counter : remote.counter) + 1;
    } else if (newPhysical == physical) {
      newCounter = counter + 1;
    } else if (newPhysical == remote.physical) {
      newCounter = remote.counter + 1;
    } else {
      newCounter = 0;
    }
    _checkCounter(newCounter);
    return Hlc(physical: newPhysical, counter: newCounter, nodeId: nodeId);
  }

  /// Serializes to the sortable text stored in `updated_at`.
  String toText() {
    final physicalText = physical.toString();
    if (physicalText.length > _physicalDigits) {
      throw HlcException(
        'HLC physical time $physical does not fit in $_physicalDigits digits.',
      );
    }
    final physicalPart = physicalText.padLeft(_physicalDigits, '0');
    final counterPart = counter.toRadixString(16).toUpperCase().padLeft(4, '0');
    return '$physicalPart-$counterPart-$nodeId';
  }

  @override
  int compareTo(Hlc other) {
    final byPhysical = physical.compareTo(other.physical);
    if (byPhysical != 0) return byPhysical;
    final byCounter = counter.compareTo(other.counter);
    if (byCounter != 0) return byCounter;
    return nodeId.compareTo(other.nodeId);
  }

  @override
  bool operator ==(Object other) =>
      other is Hlc &&
      other.physical == physical &&
      other.counter == counter &&
      other.nodeId == nodeId;

  @override
  int get hashCode => Object.hash(physical, counter, nodeId);

  @override
  String toString() => toText();

  static void _checkCounter(int value) {
    if (value > maxCounter) {
      throw HlcException(
        'HLC counter overflow: $value exceeds the maximum $maxCounter (0xFFFF).',
      );
    }
  }

  static int _wallMillis(DateTime? wallTime) =>
      (wallTime ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

  static int _max3(int a, int b, int c) {
    final ab = a > b ? a : b;
    return ab > c ? ab : c;
  }
}
