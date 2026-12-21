import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/pairing_codec.dart';
import 'package:monatiza/modules/sync/data/pairing_service.dart';
import 'package:monatiza/modules/sync/domain/pairing.dart';
import 'package:monatiza/modules/sync/domain/pairing_exceptions.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';

/// In-memory [PairingSecretStore], one per simulated phone.
class _FakeStore implements PairingSecretStore {
  Uint8List? secret;

  @override
  Future<void> save(Uint8List value) async => secret = value;

  @override
  Future<Uint8List?> read() async => secret;

  @override
  Future<bool> hasSecret() async => secret != null;

  @override
  Future<void> clear() async => secret = null;
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  PairingService service(PairingSecretStore store) => PairingService(
        deviceIdentity: DeviceIdentity(),
        store: store,
        random: Random(1), // deterministic for the test
      );

  test('generatePairingQr stores a 32-byte secret and encodes this device',
      () async {
    final store = _FakeStore();
    final deviceId = await DeviceIdentity().getOrCreate();

    final raw = await service(store).generatePairingQr();

    // Stored on this phone.
    expect(store.secret, isNotNull);
    expect(store.secret!.length, kPairingSecretLengthBytes);

    // The QR carries this device's id and the same secret.
    final decoded = const PairingCodec().decode(raw);
    expect(decoded.deviceId, deviceId);
    expect(decoded.secret, store.secret);
  });

  test('acceptScannedQr stores the secret from the scanned code', () async {
    final store = _FakeStore();
    final payload = PairingPayload(
      deviceId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
      secret: Uint8List.fromList(List<int>.generate(32, (i) => i)),
    );
    final raw = const PairingCodec().encode(payload);

    await service(store).acceptScannedQr(raw);

    expect(store.secret, payload.secret);
  });

  test('acceptScannedQr rejects a bad QR and stores nothing', () async {
    final store = _FakeStore();
    await expectLater(
      service(store).acceptScannedQr('garbage'),
      throwsA(isA<PairingFormatException>()),
    );
    expect(store.secret, isNull);
  });

  test('both phones end up with the same shared secret', () async {
    // Phone A shows the QR.
    final storeA = _FakeStore();
    final raw = await service(storeA).generatePairingQr();

    // Phone B scans it.
    final storeB = _FakeStore();
    await service(storeB).acceptScannedQr(raw);

    expect(storeB.secret, isNotNull);
    expect(storeB.secret, storeA.secret);
  });
}
