import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/sync/data/pairing_codec.dart';
import 'package:monatiza/modules/sync/domain/pairing.dart';
import 'package:monatiza/modules/sync/domain/pairing_exceptions.dart';

void main() {
  const codec = PairingCodec();
  const deviceId = 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';
  final secret = Uint8List.fromList(List<int>.generate(32, (i) => i));

  test('encode then decode round-trips the device id and secret', () {
    final raw = codec.encode(
      PairingPayload(deviceId: deviceId, secret: secret),
    );
    final decoded = codec.decode(raw);
    expect(decoded.deviceId, deviceId);
    expect(decoded.secret, secret);
  });

  test('encoded payload carries the protocol version', () {
    final raw = codec.encode(
      PairingPayload(deviceId: deviceId, secret: secret),
    );
    final map = jsonDecode(raw) as Map<String, dynamic>;
    expect(map['v'], kPairingProtocolVersion);
  });

  group('decode rejects', () {
    test('non-JSON', () {
      expect(() => codec.decode('not json'),
          throwsA(isA<PairingFormatException>()));
    });

    test('a JSON array (not an object)', () {
      expect(() => codec.decode('[1,2,3]'),
          throwsA(isA<PairingFormatException>()));
    });

    test('an unsupported version', () {
      final raw = jsonEncode({
        'v': 999,
        'device': deviceId,
        'secret': base64.encode(secret),
      });
      expect(() => codec.decode(raw),
          throwsA(isA<PairingFormatException>()));
    });

    test('a malformed device id', () {
      final raw = jsonEncode({
        'v': 1,
        'device': 'not-a-uuid',
        'secret': base64.encode(secret),
      });
      expect(() => codec.decode(raw),
          throwsA(isA<PairingFormatException>()));
    });

    test('a missing secret', () {
      final raw = jsonEncode({'v': 1, 'device': deviceId});
      expect(() => codec.decode(raw),
          throwsA(isA<PairingFormatException>()));
    });

    test('a secret of the wrong length', () {
      final raw = jsonEncode({
        'v': 1,
        'device': deviceId,
        'secret': base64.encode(Uint8List(16)),
      });
      expect(() => codec.decode(raw),
          throwsA(isA<PairingFormatException>()));
    });

    test('a secret that is not base64', () {
      final raw = '{"v":1,"device":"$deviceId","secret":"!!!notb64!!!"}';
      expect(() => codec.decode(raw),
          throwsA(isA<PairingFormatException>()));
    });
  });
}
