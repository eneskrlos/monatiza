import 'package:monatiza/core/sync/hlc.dart';

/// Carries the hand-picked (`category_source == USER`) categories of a discarded
/// receipt over to the surviving one when the same ticket is merged on both
/// phones (T-28, D7).
///
/// When two `receipt` rows share an `access_key`, one survives and the other is
/// logically deleted (see `SyncMerge`). The loser may hold categories the user
/// chose by hand; those must not be lost. This computes, from the two receipts'
/// items, which survivor items should adopt a loser's hand-picked category.
///
/// The result is deterministic: both phones, given the same two item lists,
/// produce the same plan, so the merge converges without a central authority.

const String _userSource = 'USER';

/// A receipt item as this algorithm needs to see it (a slice of `receipt_item`).
class ItemSnapshot {
  const ItemSnapshot({
    required this.id,
    required this.lineNumber,
    required this.code,
    required this.quantity,
    required this.totalPriceCents,
    required this.categoryId,
    required this.categorySource,
    required this.updatedAt,
  });

  final String id;

  /// 1-based line in the original ticket; null for rows saved before the column
  /// existed (T-25, D-75).
  final int? lineNumber;

  /// Product code; null/empty for manual lines.
  final String? code;

  final double quantity;
  final int totalPriceCents;

  /// Chosen category; null while uncategorized.
  final String? categoryId;

  /// AI | APP | USER.
  final String categorySource;

  /// HLC text (`updated_at`).
  final String updatedAt;
}

/// One survivor item that should adopt a category from the discarded receipt.
class CategoryUpdate {
  const CategoryUpdate({
    required this.itemId,
    required this.categoryId,
    required this.updatedAt,
    required this.updatedBy,
  });

  /// Survivor `receipt_item.id` to update.
  final String itemId;

  /// Category to copy (the loser's hand-picked one).
  final String? categoryId;

  /// New HLC text: the deterministic successor of the greater of the two items'
  /// HLCs, so the change outranks both inputs on the next sync.
  final String updatedAt;

  /// `updated_by` to store: the node of that greater HLC.
  final String updatedBy;
}

/// The outcome of [CategoryCarryOver.compute].
class CarryOverPlan {
  const CarryOverPlan({required this.updates, required this.lostCount});

  /// Survivor items to update (may be empty).
  final List<CategoryUpdate> updates;

  /// How many hand-picked categories could not be kept (no sure match, and no
  /// survivor item already carries that category). For the on-screen warning.
  final int lostCount;
}

class CategoryCarryOver {
  const CategoryCarryOver();

  /// Builds the plan that carries [loserItems]' hand-picked categories onto
  /// [survivorItems].
  CarryOverPlan compute({
    required List<ItemSnapshot> survivorItems,
    required List<ItemSnapshot> loserItems,
  }) {
    // Only hand-picked categories on the discarded receipt are worth moving.
    // Sorted by id so the pairing is order-independent (determinism).
    final donors = loserItems
        .where((i) => i.categorySource == _userSource)
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    final survivors = [...survivorItems]
      ..sort((a, b) => a.id.compareTo(b.id));

    final updates = <CategoryUpdate>[];
    var lost = 0;

    final usedSurvivors = <String>{};
    final unpaired = <ItemSnapshot>[];

    // Pass 1 — pair by line number, but only when the data also coincides. If
    // the line numbers match yet the data differs, fall through to the backup.
    for (final donor in donors) {
      final match = _lineNumberMatch(donor, survivors, usedSurvivors);
      if (match != null) {
        usedSurvivors.add(match.id);
        _pair(donor, match, updates);
      } else {
        unpaired.add(donor);
      }
    }

    // Pass 2 — backup match by (code, quantity, total), required to be unique in
    // BOTH receipts and each item used once. Grouping by signature guarantees
    // both conditions at once.
    final remaining =
        survivors.where((s) => !usedSurvivors.contains(s.id)).toList();
    final donorsBySig = <String, List<ItemSnapshot>>{};
    for (final d in unpaired) {
      donorsBySig.putIfAbsent(_signature(d), () => []).add(d);
    }
    final survivorsBySig = <String, List<ItemSnapshot>>{};
    for (final s in remaining) {
      survivorsBySig.putIfAbsent(_signature(s), () => []).add(s);
    }

    for (final donor in unpaired) {
      final sig = _signature(donor);
      final ds = donorsBySig[sig]!;
      final ss = survivorsBySig[sig];
      if (ds.length == 1 && ss != null && ss.length == 1) {
        _pair(donor, ss.single, updates);
      } else if (_isDistinctLoss(donor, survivors)) {
        lost++;
      }
    }

    return CarryOverPlan(updates: updates, lostCount: lost);
  }

  /// A survivor with the same line number whose data also coincides, or null.
  ItemSnapshot? _lineNumberMatch(
    ItemSnapshot donor,
    List<ItemSnapshot> survivors,
    Set<String> used,
  ) {
    if (donor.lineNumber == null) return null;
    for (final s in survivors) {
      if (used.contains(s.id)) continue;
      if (s.lineNumber != donor.lineNumber) continue;
      if (_dataCoincides(donor, s)) return s;
    }
    return null;
  }

  bool _dataCoincides(ItemSnapshot a, ItemSnapshot b) =>
      a.quantity == b.quantity &&
      a.totalPriceCents == b.totalPriceCents &&
      _codeCoincides(a.code, b.code);

  /// Both absent, or both present and equal. If one has a code and the other
  /// does not, they do not coincide.
  bool _codeCoincides(String? a, String? b) {
    final ea = a == null || a.isEmpty;
    final eb = b == null || b.isEmpty;
    if (ea && eb) return true;
    if (ea != eb) return false;
    return a == b;
  }

  /// Signature for the backup match. Items with different codes never share one;
  /// an item with a code and one without never share one (different sentinel).
  String _signature(ItemSnapshot i) {
    final codeKey = (i.code == null || i.code!.isEmpty) ? '\u0000' : i.code!;
    return '$codeKey|${i.quantity}|${i.totalPriceCents}';
  }

  /// Decides the winning category for a matched pair and, if it changes the
  /// survivor, appends the update. Never counts toward [CarryOverPlan.lostCount]:
  /// a matched pair is a resolved outcome, not a loss.
  void _pair(
    ItemSnapshot donor,
    ItemSnapshot survivor,
    List<CategoryUpdate> updates,
  ) {
    final bool take;
    if (survivor.categorySource != _userSource) {
      // The survivor's category was not hand-picked → the loser's hand-picked
      // one wins, whatever the timestamps.
      take = true;
    } else {
      // Both hand-picked → the greater HLC wins (the later human choice).
      take = Hlc.parse(donor.updatedAt).compareTo(Hlc.parse(survivor.updatedAt)) >
          0;
    }
    if (!take) return;
    // Already the same category (e.g. an idempotent re-run after a first merge):
    // nothing to change, and no new HLC, so the sync converges.
    if (donor.categoryId == survivor.categoryId) return;

    final successor = _successor(donor.updatedAt, survivor.updatedAt);
    updates.add(CategoryUpdate(
      itemId: survivor.id,
      categoryId: donor.categoryId,
      updatedAt: successor.toText(),
      updatedBy: successor.nodeId,
    ));
  }

  /// A hand-picked category is "lost" only when no survivor item already carries
  /// it (otherwise it effectively survived elsewhere on the ticket).
  bool _isDistinctLoss(ItemSnapshot donor, List<ItemSnapshot> survivors) {
    if (donor.categoryId == null) return false;
    return !survivors.any((s) => s.categoryId == donor.categoryId);
  }

  /// The deterministic successor of the greater of [aText] and [bText]: same
  /// node and time, counter + 1 (overflow → next millisecond, counter 0). It is
  /// strictly greater than both inputs, and identical on both phones.
  Hlc _successor(String aText, String bText) {
    final a = Hlc.parse(aText);
    final b = Hlc.parse(bText);
    final m = a.compareTo(b) >= 0 ? a : b;
    if (m.counter < Hlc.maxCounter) {
      return Hlc(physical: m.physical, counter: m.counter + 1, nodeId: m.nodeId);
    }
    return Hlc(physical: m.physical + 1, counter: 0, nodeId: m.nodeId);
  }
}
