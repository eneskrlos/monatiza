/// Validation errors raised when saving a manual expense (RF-06).
sealed class ManualExpenseException implements Exception {
  const ManualExpenseException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The description is empty.
class EmptyDescriptionException extends ManualExpenseException {
  const EmptyDescriptionException() : super('The description is required.');
}

/// The amount is missing or not greater than zero.
class InvalidAmountException extends ManualExpenseException {
  const InvalidAmountException() : super('The amount must be greater than 0.');
}

/// The chosen category does not exist, is inactive, or is the reserved one.
class InvalidCategoryException extends ManualExpenseException {
  const InvalidCategoryException() : super('Choose an active category.');
}
