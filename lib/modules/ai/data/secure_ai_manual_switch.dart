import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:monatiza/core/security/secure_storage.dart';
import 'package:monatiza/modules/ai/domain/ai_manual_switch.dart';

/// [AiManualSwitch] backed by `flutter_secure_storage` (RF-05.5, D-60).
class SecureAiManualSwitch implements AiManualSwitch {
  SecureAiManualSwitch({FlutterSecureStorage? storage})
      : _storage = storage ?? appSecureStorage;

  static const String _key = 'ai_no_ai_forced';

  final FlutterSecureStorage _storage;

  @override
  Future<bool> isNoAiForced() async =>
      (await _storage.read(key: _key)) == 'true';

  @override
  Future<void> setNoAiForced(bool value) =>
      _storage.write(key: _key, value: value ? 'true' : 'false');
}
