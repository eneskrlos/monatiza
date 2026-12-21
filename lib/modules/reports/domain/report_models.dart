/// Value objects for the reports module (RF-09). Amounts are in cents (`int`).
library;

/// A closed date range `[start, end]` (both inclusive), used to filter the
/// "spending by category" and "category detail" views.
class DateRange {
  const DateRange({required this.start, required this.end});

  /// First day included.
  final DateTime start;

  /// Last day included.
  final DateTime end;

  /// The whole calendar month that contains [day].
  factory DateRange.month(DateTime day) {
    final start = DateTime(day.year, day.month, 1);
    final end = DateTime(day.year, day.month + 1, 0); // day 0 → last of month
    return DateRange(start: start, end: end);
  }

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// Total spent in one category over a period (RF-09, view 1).
class CategoryTotal {
  const CategoryTotal({
    required this.categoryId,
    required this.categoryName,
    required this.totalCents,
  });

  final String categoryId;

  /// Display name (pt_BR), from the `category` table.
  final String categoryName;

  final int totalCents;
}

/// Total spent in one category in one month (RF-09, view 2). The presentation
/// layer pivots these into one line per category across the month axis.
class MonthlyCategoryTotal {
  const MonthlyCategoryTotal({
    required this.month,
    required this.categoryId,
    required this.categoryName,
    required this.totalCents,
  });

  /// Calendar month as `YYYY-MM`.
  final String month;

  final String categoryId;

  final String categoryName;

  final int totalCents;
}

/// Total spent on one product (by description) over a period (RF-09, view 3).
class ProductTotal {
  const ProductTotal({
    required this.description,
    required this.totalCents,
    required this.lineCount,
  });

  final String description;

  final int totalCents;

  /// How many receipt lines were summed.
  final int lineCount;
}
