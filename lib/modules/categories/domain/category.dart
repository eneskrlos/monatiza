/// A spending category (RF-07). Names are in pt_BR (D-22); they are data, not
/// code. Top-level categories have a null [parentId]; subcategories point to
/// their parent.
class Category {
  const Category({
    required this.id,
    required this.name,
    required this.parentId,
    required this.active,
  });

  /// UUID primary key.
  final String id;

  /// Display name, in pt_BR.
  final String name;

  /// Parent category id, or null for a top-level category.
  final String? parentId;

  /// Whether the category is active (inactive ones are hidden but kept, so past
  /// receipts stay valid — RF-07.2).
  final bool active;

  /// True when this is a top-level category.
  bool get isTopLevel => parentId == null;

  @override
  bool operator ==(Object other) =>
      other is Category &&
      other.id == id &&
      other.name == name &&
      other.parentId == parentId &&
      other.active == active;

  @override
  int get hashCode => Object.hash(id, name, parentId, active);

  @override
  String toString() =>
      'Category(id: $id, name: $name, parentId: $parentId, active: $active)';
}
