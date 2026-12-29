import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

// These tests use REAL loopback sockets, so they must NOT initialize the
// Flutter test binding (which stubs HttpClient to return 400). Device ids are
// supplied by a fixed identity, avoiding secure storage entirely.

class _FixedIdentity extends DeviceIdentity {
  _FixedIdentity(this._id);
  final String _id;
  @override
  Future<String> getOrCreate() async => _id;
}

class _FakeSecrets implements PairingSecretStore {
  _FakeSecrets(this.secret);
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

class _FakePeers implements SyncPeerStore {
  final List<String> ids = [];
  final Map<String, String> sent = {};
  final Map<String, String> received = {};

  @override
  Future<void> recordPeer(String deviceId) async {
    if (!ids.contains(deviceId)) ids.add(deviceId);
  }

  @override
  Future<List<String>> peerIds() async => ids;

  @override
  Future<String?> lastHlcSent(String deviceId) async => sent[deviceId];

  @override
  Future<String?> lastHlcReceived(String deviceId) async => received[deviceId];

  @override
  Future<void> advanceSent(String deviceId, String hlc) async {
    final current = sent[deviceId];
    if (current == null || current.compareTo(hlc) < 0) sent[deviceId] = hlc;
  }

  @override
  Future<void> advanceReceived(String deviceId, String hlc) async {
    final current = received[deviceId];
    if (current == null || current.compareTo(hlc) < 0) received[deviceId] = hlc;
  }

  final Map<String, String> syncedAt = {};

  @override
  Future<List<SyncPeerInfo>> peers() async =>
      [for (final id in ids) (deviceId: id, name: id, lastSyncAt: syncedAt[id])];

  @override
  Stream<List<SyncPeerInfo>> watchPeers() => Stream.value(
      [for (final id in ids) (deviceId: id, name: id, lastSyncAt: syncedAt[id])]);

  @override
  Future<void> markSynced(String deviceId, String isoAt) async {
    if (!ids.contains(deviceId)) ids.add(deviceId);
    syncedAt[deviceId] = isoAt;
  }

  @override
  Future<void> rename(String deviceId, String name) async {}
}

Uint8List _secretOf(int seed) =>
    Uint8List.fromList(List<int>.generate(32, (i) => (i + seed) % 256));

void main() {
  test('paired phones complete the handshake and record each other', () async {
    final secret = _secretOf(0);
    final serverPeers = _FakePeers();
    final server = SyncServer(
      secretStore: _FakeSecrets(secret),
      deviceIdentity: _FixedIdentity('server-id'),
      peerStore: serverPeers,
    );
    final port = await server.start();
    addTearDown(server.stop);

    final clientPeers = _FakePeers();
    final client = SyncClient(
      secretStore: _FakeSecrets(secret),
      deviceIdentity: _FixedIdentity('client-id'),
      peerStore: clientPeers,
    );

    final session = await client.connect(
      DiscoveredPeer(deviceId: 'server-id', host: '127.0.0.1', port: port),
    );

    expect(session.peerDeviceId, 'server-id'); // client learned the server
    expect(clientPeers.ids, ['server-id']);
    expect(serverPeers.ids, ['client-id']); // server learned the client
  });

  test('a peer without the shared secret is rejected', () async {
    final server = SyncServer(
      secretStore: _FakeSecrets(_secretOf(0)),
      deviceIdentity: _FixedIdentity('server-id'),
      peerStore: _FakePeers(),
    );
    final port = await server.start();
    addTearDown(server.stop);

    final client = SyncClient(
      secretStore: _FakeSecrets(_secretOf(9)), // different secret
      deviceIdentity: _FixedIdentity('client-id'),
      peerStore: _FakePeers(),
    );

    await expectLater(
      client.connect(
        DiscoveredPeer(deviceId: 'server-id', host: '127.0.0.1', port: port),
      ),
      throwsA(isA<SyncAuthException>()),
    );
  });

  test('an unpaired server (no secret) rejects the handshake', () async {
    final server = SyncServer(
      secretStore: _FakeSecrets(null),
      deviceIdentity: _FixedIdentity('server-id'),
      peerStore: _FakePeers(),
    );
    final port = await server.start();
    addTearDown(server.stop);

    final client = SyncClient(
      secretStore: _FakeSecrets(_secretOf(0)),
      deviceIdentity: _FixedIdentity('client-id'),
      peerStore: _FakePeers(),
    );

    await expectLater(
      client.connect(
        DiscoveredPeer(deviceId: 'server-id', host: '127.0.0.1', port: port),
      ),
      throwsA(isA<SyncAuthException>()),
    );
  });

  test('an unreachable peer surfaces SyncUnavailableException', () async {
    final client = SyncClient(
      secretStore: _FakeSecrets(_secretOf(0)),
      deviceIdentity: _FixedIdentity('client-id'),
      peerStore: _FakePeers(),
      timeout: const Duration(milliseconds: 500),
    );

    await expectLater(
      client.connect(
        const DiscoveredPeer(deviceId: 'x', host: '127.0.0.1', port: 1),
      ),
      throwsA(isA<SyncUnavailableException>()),
    );
  });

  test('server returns 426 and records nothing for an older-version client '
      '(T-25)', () async {
    // Raw request declaring protocol v1 (an older app): the v3 server must
    // answer 426 Upgrade Required and NOT record the peer — no data exchanged.
    final serverPeers = _FakePeers();
    final server = SyncServer(
      secretStore: _FakeSecrets(_secretOf(0)),
      deviceIdentity: _FixedIdentity('server-id'),
      peerStore: serverPeers,
    );
    final port = await server.start();
    addTearDown(server.stop);

    final http = HttpClient();
    addTearDown(() => http.close(force: true));
    final req = await http.postUrl(Uri(
        scheme: 'http', host: '127.0.0.1', port: port, path: '/sync/handshake'));
    req.headers.contentType = ContentType.json;
    req.write('{"v":1,"cnonce":"x","device":"old-client","proof":"p"}');
    final resp = await req.close();
    await resp.drain<void>();

    expect(resp.statusCode, HttpStatus.upgradeRequired); // 426
    expect(serverPeers.ids, isEmpty); // nothing recorded, nothing exchanged
  });

  test('client reports an outdated peer from 426 and from a v2 400 (T-25)',
      () async {
    for (final status in [HttpStatus.upgradeRequired, HttpStatus.badRequest]) {
      final peer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      peer.listen((r) async {
        r.response.statusCode = status; // 426 (v3 peer) or 400 (shipped v2)
        r.response.write('{"error":"version"}');
        await r.response.close();
      });
      addTearDown(() => peer.close(force: true));

      final client = SyncClient(
        secretStore: _FakeSecrets(_secretOf(0)),
        deviceIdentity: _FixedIdentity('client-id'),
        peerStore: _FakePeers(),
      );

      await expectLater(
        client.connect(DiscoveredPeer(
            deviceId: 'peer', host: '127.0.0.1', port: peer.port)),
        throwsA(isA<SyncOutdatedPeerException>()),
        reason: 'status $status should map to an outdated peer',
      );
    }
  });
}
