/// Localized texts shown in the device authentication prompt.
///
/// Kept Flutter-free so [Authenticator] stays in the domain layer. The
/// presentation layer builds this from the pt_BR strings; the data layer maps
/// it to the plugin's `AndroidAuthMessages` (T-21).
class PromptMessages {
  const PromptMessages({
    required this.reason,
    required this.title,
    required this.hint,
    required this.cancel,
  });

  /// The main reason, shown as the prompt subtitle/description.
  final String reason;

  /// The prompt title.
  final String title;

  /// A short hint on how to authenticate.
  final String hint;

  /// The label of the cancel button.
  final String cancel;
}

/// Abstraction over the device authentication, so the lock logic can be tested
/// without the `local_auth` plugin.
abstract interface class Authenticator {
  /// Whether the device can authenticate the user, i.e. it has biometrics or a
  /// device credential (screen lock) configured.
  Future<bool> canAuthenticate();

  /// Prompts the user to authenticate, showing [messages] in the system dialog.
  ///
  /// Returns true on success, false if the user failed or cancelled.
  Future<bool> authenticate(PromptMessages messages);
}
