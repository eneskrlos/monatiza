/// Role of a household member (doc/plan.md section 2). Stored as TEXT in the
/// `user.role` column (D-29); both MVP users are ADMIN, MEMBER is reserved.
enum UserRole {
  admin('ADMIN'),
  member('MEMBER');

  const UserRole(this.value);

  /// The value persisted in the database.
  final String value;

  /// Parses a stored value; throws [ArgumentError] on an unknown one.
  static UserRole fromValue(String value) =>
      UserRole.values.firstWhere((r) => r.value == value,
          orElse: () => throw ArgumentError.value(value, 'value', 'Unknown role'));
}
