import 'dart:typed_data';

/// Pairing data exchanged once between the two phones (RF-10.1).
///
/// One phone shows it as a QR (its device id + a fresh 32-byte secret); the
/// other scans it. Both then hold the same [secret] in secure storage, which
/// later authenticates and keys the encrypted sync channel (T-14/T-15).
class PairingPayload {
  const PairingPayload({required this.deviceId, required this.secret});

  /// The showing device's stable id (UUID).
  final String deviceId;

  /// The shared secret: exactly [kPairingSecretLengthBytes] random bytes.
  final Uint8List secret;
}

/// Current pairing-QR protocol version. Bump it if the payload shape changes.
const int kPairingProtocolVersion = 1;

/// Length of the shared secret, in bytes (RF-10.1: "secreto aleatorio de 32
/// bytes").
const int kPairingSecretLengthBytes = 32;
