import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/device_identity.dart';

void main() {
  final uuidV4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

  test('creates a UUID on first use and reuses it afterwards', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final identity = DeviceIdentity();

    final first = await identity.getOrCreate();
    expect(first, matches(uuidV4));

    final second = await identity.getOrCreate();
    expect(second, first, reason: 'the device id must be stable');
  });

  test('returns the already stored id', () async {
    const stored = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
    FlutterSecureStorage.setMockInitialValues(
      {DeviceIdentity.keyName: stored},
    );
    expect(await DeviceIdentity().getOrCreate(), stored);
  });
}
