import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

class _FakeSecrets implements PairingSecretStore {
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
  @override
  Future<void> recordPeer(String deviceId) async {}
  @override
  Future<List<String>> peerIds() async => const [];
  @override
  Future<String?> lastHlcSent(String deviceId) async => null;
  @override
  Future<String?> lastHlcReceived(String deviceId) async => null;
  @override
  Future<void> advanceSent(String deviceId, String hlc) async {}
  @override
  Future<void> advanceReceived(String deviceId, String hlc) async {}
  @override
  Future<List<SyncPeerInfo>> peers() async => const [];
  @override
  Stream<List<SyncPeerInfo>> watchPeers() => Stream.value(const []);
  @override
  Future<void> markSynced(String deviceId, String isoAt) async {}
  @override
  Future<void> rename(String deviceId, String name) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  SyncServer build() => SyncServer(
        secretStore: _FakeSecrets(),
        deviceIdentity: DeviceIdentity(),
        peerStore: _FakePeers(),
      );

  test('prefers the stable port and reports running', () async {
    final server = build();
    addTearDown(server.stop);

    final port = await server.start();

    expect(port, SyncServer.preferredPort);
    expect(server.isRunning, isTrue);
    expect(server.port, port);
  });

  test('start() is idempotent: two calls leave a single socket', () async {
    final server = build();
    addTearDown(server.stop);

    // Two quick calls must bind once and return the same port.
    final ports = await Future.wait([server.start(), server.start()]);
    expect(ports[0], ports[1]);

    // Exactly one socket holds the port: a fresh bind on it must fail.
    await expectLater(
      HttpServer.bind(InternetAddress.anyIPv4, ports[0]),
      throwsA(isA<SocketException>()),
    );
  });

  test('falls back to an ephemeral port when the stable one is taken',
      () async {
    // Occupy the preferred port with an unrelated socket.
    final blocker =
        await HttpServer.bind(InternetAddress.anyIPv4, SyncServer.preferredPort);
    addTearDown(() => blocker.close(force: true));

    final server = build();
    addTearDown(server.stop);

    final port = await server.start();

    expect(port, isNot(SyncServer.preferredPort));
    expect(port, greaterThan(0));
    expect(server.isRunning, isTrue);
  });

  test('stop() releases the socket so the port can be reused', () async {
    final server = build();
    final port = await server.start();
    await server.stop();

    expect(server.isRunning, isFalse);
    expect(server.port, isNull);

    // The port is free again.
    final reuse = await HttpServer.bind(InternetAddress.anyIPv4, port);
    await reuse.close(force: true);
  });

  test('is not exchanging with any peer when idle', () async {
    final server = build();
    addTearDown(server.stop);
    await server.start();

    expect(server.isExchangingWith('whoever'), isFalse);
  });
}
