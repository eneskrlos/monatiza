/// Tells the user that a merge could not keep some hand-picked categories of a
/// discarded receipt (T-28, D7). Shown on screen only — never logged.
class LostCategoryWarning {
  const LostCategoryWarning({
    required this.merchant,
    required this.issuedAt,
    required this.count,
  });

  /// Surviving receipt's merchant; null when it has none (e.g. a manual note).
  final String? merchant;

  /// Surviving receipt's `issued_at` (ISO 8601).
  final String issuedAt;

  /// How many hand-picked categories could not be kept (≥ 1).
  final int count;
}
