import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:monatiza/modules/ai/data/secure_ai_manual_switch.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('the no-AI flag persists across a new switch instance (app restart)',
      () async {
    await SecureAiManualSwitch().setNoAiForced(true);

    // A fresh instance stands in for reopening the app: the value is still set.
    expect(await SecureAiManualSwitch().isNoAiForced(), isTrue);

    await SecureAiManualSwitch().setNoAiForced(false);
    expect(await SecureAiManualSwitch().isNoAiForced(), isFalse);
  });

  test('defaults to AI enabled when nothing was ever stored', () async {
    expect(await SecureAiManualSwitch().isNoAiForced(), isFalse);
  });
}
