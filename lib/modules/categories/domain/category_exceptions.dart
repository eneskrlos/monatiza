/// Errors raised by the categories module (RF-07).
sealed class CategoryException implements Exception {
  const CategoryException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The acting user is not an ADMIN (RF-07.1).
class AdminRequiredException extends CategoryException {
  const AdminRequiredException()
      : super('Only an ADMIN can manage categories.');
}

/// A reserved category (e.g. `Sem categoria`) cannot be modified or removed
/// (RF-07.5).
class ReservedCategoryException extends CategoryException {
  const ReservedCategoryException(this.categoryId)
      : super('The reserved category cannot be changed.');

  final String categoryId;
}

/// The category has associated receipt items, so it cannot be deleted; it must
/// be deactivated instead (RF-07.2).
class CategoryHasReceiptsException extends CategoryException {
  const CategoryHasReceiptsException(this.categoryId)
      : super('A category with receipts cannot be deleted; deactivate it.');

  final String categoryId;
}

/// The category still has active subcategories, so it cannot be deleted.
class CategoryHasChildrenException extends CategoryException {
  const CategoryHasChildrenException(this.categoryId)
      : super('A category with active subcategories cannot be deleted.');

  final String categoryId;
}

/// No category with the given id exists.
class CategoryNotFoundException extends CategoryException {
  const CategoryNotFoundException(this.categoryId)
      : super('Category not found.');

  final String categoryId;
}

/// The requested operation received invalid input (e.g. an empty name, or a
/// merge of a category into itself).
class InvalidCategoryOperationException extends CategoryException {
  const InvalidCategoryOperationException(super.message);
}
