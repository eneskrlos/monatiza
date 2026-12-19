import 'package:local_auth/local_auth.dart';

import 'package:monatiza/modules/app_lock/domain/authenticator.dart';

/// [Authenticator] backed by the `local_auth` plugin.
class LocalAuthAuthenticator implements Authenticator {
  LocalAuthAuthenticator([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> canAuthenticate() => _auth.isDeviceSupported();

  @override
  Future<bool> authenticate(String localizedReason) async {
    try {
      return await _auth.authenticate(
        localizedReason: localizedReason,
        // false => biometrics OR the device screen lock (PIN/pattern/password).
        biometricOnly: false,
        // Retry on foregrounding instead of failing when the prompt backgrounds
        // the app.
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      // Hardware/enrolment errors are treated as "not unlocked".
      return false;
    }
  }
}
