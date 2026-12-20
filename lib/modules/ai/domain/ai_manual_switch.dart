/// The user's manual "no-AI mode" switch (RF-05.5). Persisted so it survives a
/// restart (D-60). The interface lives in `domain/`; the implementation in
/// `data/` uses `flutter_secure_storage`.
abstract interface class AiManualSwitch {
  /// Whether the user forced the no-AI mode.
  Future<bool> isNoAiForced();

  /// Turns the manual no-AI mode on or off.
  Future<void> setNoAiForced(bool value);
}
