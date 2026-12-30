/// Thrown at startup when the database file exists but its encryption key is
/// missing or unreadable from secure storage.
///
/// In that case the app refuses to open or recreate anything: it must never
/// generate a new key over existing encrypted data (that would brick it) nor
/// delete the data. The user sees a message saying nothing was erased, with a
/// retry button. See D-80 and [resolveDatabaseKey].
class DatabaseLockedException implements Exception {
  const DatabaseLockedException();

  @override
  String toString() => 'DatabaseLockedException';
}
