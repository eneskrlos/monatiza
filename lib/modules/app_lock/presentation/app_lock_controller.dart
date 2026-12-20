import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/modules/app_lock/data/local_auth_authenticator.dart';
import 'package:monatiza/modules/app_lock/domain/authenticator.dart';

/// Lock state of the app.
enum AppLockStatus {
  /// Needs authentication before showing content.
  locked,

  /// Authenticated; content is visible.
  unlocked,

  /// The device has no screen lock configured; access is not allowed.
  unsupported,
}

/// The device authenticator. Overridden in tests.
final authenticatorProvider = Provider<Authenticator>((ref) {
  return LocalAuthAuthenticator();
});

/// Holds and drives the app lock state (RF-08). Starts locked.
final appLockControllerProvider =
    NotifierProvider<AppLockController, AppLockStatus>(AppLockController.new);

class AppLockController extends Notifier<AppLockStatus> {
  bool _authenticating = false;

  @override
  AppLockStatus build() => AppLockStatus.locked;

  Authenticator get _authenticator => ref.read(authenticatorProvider);

  /// Call when the app goes to the background. Locks it, unless an
  /// authentication is in progress (the prompt itself backgrounds the app).
  void markBackgrounded() {
    if (_authenticating) return;
    if (state == AppLockStatus.unlocked) {
      state = AppLockStatus.locked;
    }
  }

  /// Attempts to unlock. [localizedReason] is shown in the system prompt.
  ///
  /// If the device has no screen lock, moves to [AppLockStatus.unsupported].
  Future<void> authenticate(String localizedReason) async {
    if (_authenticating || state == AppLockStatus.unlocked) return;
    _authenticating = true;
    try {
      if (!await _authenticator.canAuthenticate()) {
        state = AppLockStatus.unsupported;
        return;
      }
      final ok = await _authenticator.authenticate(localizedReason);
      state = ok ? AppLockStatus.unlocked : AppLockStatus.locked;
    } finally {
      _authenticating = false;
    }
  }
}
