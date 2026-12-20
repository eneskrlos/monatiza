/// Abstraction over the device authentication, so the lock logic can be tested
/// without the `local_auth` plugin.
abstract interface class Authenticator {
  /// Whether the device can authenticate the user, i.e. it has biometrics or a
  /// device credential (screen lock) configured.
  Future<bool> canAuthenticate();

  /// Prompts the user to authenticate with [localizedReason].
  ///
  /// Returns true on success, false if the user failed or cancelled.
  Future<bool> authenticate(String localizedReason);
}
