import 'package:monatiza/modules/app_lock/app_lock.dart';

/// Test double for [Authenticator].
class FakeAuthenticator implements Authenticator {
  FakeAuthenticator({this.supported = true, this.unlocks = true});

  /// Whether the device reports a configured screen lock.
  final bool supported;

  /// Whether [authenticate] succeeds.
  final bool unlocks;

  int authenticateCalls = 0;

  /// The messages passed to the last [authenticate] call, for assertions.
  PromptMessages? lastMessages;

  @override
  Future<bool> canAuthenticate() async => supported;

  @override
  Future<bool> authenticate(PromptMessages messages) async {
    authenticateCalls++;
    lastMessages = messages;
    return unlocks;
  }
}
