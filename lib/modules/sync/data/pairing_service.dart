import 'dart:math';
import 'dart:typed_data';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/pairing_codec.dart';
import 'package:monatiza/modules/sync/domain/pairing.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';

/// Drives the one-time pairing (RF-10.1): generate-and-show on one phone,
/// accept-scanned on the other. Both ends store the same shared secret.
class PairingService {
  PairingService({
    required DeviceIdentity deviceIdentity,
    required PairingSecretStore store,
    PairingCodec codec = const PairingCodec(),
    Random? random,
  })  : _identity = deviceIdentity,
        _secretStore = store,
        _pairingCodec = codec,
        _random = random ?? Random.secure();

  final DeviceIdentity _identity;
  final PairingSecretStore _secretStore;
  final PairingCodec _pairingCodec;
  final Random _random;

  /// Creates a fresh 32-byte secret, stores it on this phone, and returns the
  /// QR content for the other phone to scan. Generating a new code replaces any
  /// previous pairing.
  Future<String> generatePairingQr() async {
    final deviceId = await _identity.getOrCreate();
    final secret = _randomSecret();
    await _secretStore.save(secret);
    return _pairingCodec
        .encode(PairingPayload(deviceId: deviceId, secret: secret));
  }

  /// Validates a scanned QR and stores its secret on this phone. Returns the
  /// other phone's device id (carried in the QR), so the caller can register it
  /// provisionally as a peer (T-26) — this does not authenticate it; the
  /// handshake still must run. Throws [PairingFormatException] (from the codec)
  /// if the QR is not ours.
  Future<String> acceptScannedQr(String raw) async {
    final payload = _pairingCodec.decode(raw);
    await _secretStore.save(payload.secret);
    return payload.deviceId;
  }

  Uint8List _randomSecret() {
    final bytes = Uint8List(kPairingSecretLengthBytes);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return bytes;
  }
}
