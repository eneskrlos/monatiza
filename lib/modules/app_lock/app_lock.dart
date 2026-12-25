/// Public API of the app_lock module (RF-08).
///
/// Only this file may be imported by other modules.
library;

export 'domain/authenticator.dart' show Authenticator, PromptMessages;
export 'presentation/app_lock_controller.dart'
    show AppLockStatus, appLockControllerProvider, authenticatorProvider;
export 'presentation/app_lock_gate.dart' show AppLockGate;
