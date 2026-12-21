import 'dart:convert';
import 'dart:typed_data';

import 'package:monatiza/modules/sync/domain/pairing.dart';
import 'package:monatiza/modules/sync/domain/pairing_exceptions.dart';

/// Encodes/decodes the pairing QR content (RF-10.1).
///
/// The payload is a small JSON object so it can grow and stay self-describing:
/// `{"v":1,"device":"<uuid>","secret":"<base64 of 32 bytes>"}`. No device name
/// is carried (that belongs to Settings, T-17, D-62-adjacent decision).
class PairingCodec {
  const PairingCodec();

  /// UUID v4 canonical form (8-4-4-4-12 hex).
  static final RegExp _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  String encode(PairingPayload payload) {
    return jsonEncode(<String, Object>{
      'v': kPairingProtocolVersion,
      'device': payload.deviceId,
      'secret': base64.encode(payload.secret),
    });
  }

  /// Parses and validates [raw]. Throws [PairingFormatException] on anything
  /// unexpected (not our JSON, wrong version, bad id, or a secret that is not
  /// exactly [kPairingSecretLengthBytes] bytes).
  PairingPayload decode(String raw) {
    final Object? parsed;
    try {
      parsed = jsonDecode(raw);
    } on FormatException {
      throw const PairingFormatException('not valid JSON');
    }
    if (parsed is! Map) {
      throw const PairingFormatException('not a JSON object');
    }

    if (parsed['v'] != kPairingProtocolVersion) {
      throw const PairingFormatException('unsupported protocol version');
    }

    final device = parsed['device'];
    if (device is! String || !_uuid.hasMatch(device)) {
      throw const PairingFormatException('missing or invalid device id');
    }

    final secretB64 = parsed['secret'];
    if (secretB64 is! String || secretB64.isEmpty) {
      throw const PairingFormatException('missing secret');
    }
    final Uint8List secret;
    try {
      secret = base64.decode(secretB64);
    } on FormatException {
      throw const PairingFormatException('secret is not base64');
    }
    if (secret.length != kPairingSecretLengthBytes) {
      throw const PairingFormatException('secret has the wrong length');
    }

    return PairingPayload(deviceId: device, secret: secret);
  }
}
