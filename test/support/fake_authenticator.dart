import 'package:monatiza/modules/app_lock/app_lock.dart';

/// Test double for [Authenticator].
class FakeAuthenticator implements Authenticator {
  FakeAuthenticator({this.supported = true, this.unlocks = true});

  /// Whether the device reports a configured screen lock.
  final bool supported;

  /// Whether [authenticate] succeeds.
  final bool unlocks;

  int authenticateCalls = 0;

  @override
  Future<bool> canAuthenticate() async => supported;

  @override
  Future<bool> authenticate(String localizedReason) async {
    authenticateCalls++;
    return unlocks;
  }
}
