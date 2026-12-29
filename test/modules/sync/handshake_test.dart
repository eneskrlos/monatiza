import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/modules/sync/data/handshake.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';

void main() {
  final handshake = Handshake();
  final secret = Uint8List.fromList(List<int>.generate(32, (i) => i));
  final wrongSecret = Uint8List.fromList(List<int>.generate(32, (i) => 255 - i));

  const clientId = 'cccccccc-1111-4111-8111-111111111111';
  const serverId = 'ssssssss-2222-4222-8222-222222222222';

  test('matching secret: both sides derive the same key and learn peer ids',
      () async {
    final hs = await handshake.beginClient(
      secret: secret,
      clientDeviceId: clientId,
    );
    final server = await handshake.serverRespond(
      secret: secret,
      serverDeviceId: serverId,
      requestJson: hs.request,
    );
    final clientSession = await handshake.clientFinish(
      secret: secret,
      handshake: hs,
      responseJson: server.response,
    );

    // Same session key on both ends.
    expect(clientSession.key, server.session.key);
    // Each learned the other's device id.
    expect(server.session.peerDeviceId, clientId);
    expect(clientSession.peerDeviceId, serverId);
  });

  test('server rejects a client that does not share the secret', () async {
    final hs = await handshake.beginClient(
      secret: wrongSecret,
      clientDeviceId: clientId,
    );
    await expectLater(
      handshake.serverRespond(
        secret: secret,
        serverDeviceId: serverId,
        requestJson: hs.request,
      ),
      throwsA(isA<SyncAuthException>()),
    );
  });

  test('client rejects a response it cannot authenticate (secret mismatch)',
      () async {
    final hs = await handshake.beginClient(
      secret: secret,
      clientDeviceId: clientId,
    );
    final server = await handshake.serverRespond(
      secret: secret,
      serverDeviceId: serverId,
      requestJson: hs.request,
    );
    // Finishing with a different secret must fail (the proof won't verify).
    await expectLater(
      handshake.clientFinish(
        secret: wrongSecret,
        handshake: hs,
        responseJson: server.response,
      ),
      throwsA(isA<SyncAuthException>()),
    );
  });

  test('malformed request is a protocol error', () async {
    await expectLater(
      handshake.serverRespond(
        secret: secret,
        serverDeviceId: serverId,
        requestJson: 'not json',
      ),
      throwsA(isA<SyncProtocolException>()),
    );
  });

  test('a peer on a different protocol version is reported as outdated (T-25)',
      () async {
    // A Monatiza app on another schema version declares a different `v`; the
    // handshake must reject it as outdated (before any data), not as a generic
    // protocol error, so the user is told to update both phones.
    await expectLater(
      handshake.serverRespond(
        secret: secret,
        serverDeviceId: serverId,
        requestJson: '{"v":1,"cnonce":"x","device":"d","proof":"p"}',
      ),
      throwsA(isA<SyncOutdatedPeerException>()),
    );
  });
}
