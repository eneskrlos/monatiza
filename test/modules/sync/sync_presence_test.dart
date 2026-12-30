import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_presence.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

class _FakeSecrets implements PairingSecretStore {
  _FakeSecrets({bool paired = false})
      : secret = paired ? Uint8List(32) : null;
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

/// Records advertise/stop calls; browsing is a no-op.
class _RecordingDiscovery implements SyncDiscovery {
  int advertiseCount = 0;
  int stopCount = 0;
  int? lastPort;
  @override
  Future<void> advertise({required int port, required String deviceId}) async {
    advertiseCount++;
    lastPort = port;
  }

  @override
  Stream<DiscoveredPeer> discover({required String ownDeviceId}) =>
      const Stream.empty();
  @override
  Stream<SyncDiscoveryEvent> browseDiagnostic({required String ownDeviceId}) =>
      const Stream.empty();
  @override
  Future<void> stop() async => stopCount++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  ({SyncPresence presence, _RecordingDiscovery lan, SyncServer server}) build({
    required bool paired,
  }) {
    final secrets = _FakeSecrets(paired: paired);
    final server = SyncServer(
      secretStore: secrets,
      deviceIdentity: DeviceIdentity(),
      peerStore: _FakePeers(),
    );
    final lan = _RecordingDiscovery();
    final presence = SyncPresence(
      server: () async => server,
      discovery: lan,
      secretStore: secrets,
      deviceIdentity: DeviceIdentity(),
      networkCheck: const Duration(hours: 1), // never fires during the test
    );
    addTearDown(presence.stop);
    return (presence: presence, lan: lan, server: server);
  }

  test('does nothing when not paired', () async {
    final b = build(paired: false);
    await b.presence.start();

    expect(b.presence.active, isFalse);
    expect(b.presence.port, isNull);
    expect(b.lan.advertiseCount, 0);
    expect(b.server.isRunning, isFalse);
  });

  test('when paired, brings the server up and advertises its port', () async {
    final b = build(paired: true);
    await b.presence.start();

    expect(b.presence.active, isTrue);
    expect(b.presence.port, isNotNull);
    expect(b.server.isRunning, isTrue);
    expect(b.lan.advertiseCount, 1);
    expect(b.lan.lastPort, b.presence.port);
  });

  test('two quick start() calls leave a single socket and one advertisement',
      () async {
    final b = build(paired: true);
    await Future.wait([b.presence.start(), b.presence.start()]);

    expect(b.presence.active, isTrue);
    expect(b.lan.advertiseCount, 1);
    expect(b.server.isRunning, isTrue);
  });

  test('stop() takes it off the air and releases the socket', () async {
    final b = build(paired: true);
    await b.presence.start();
    await b.presence.stop();

    expect(b.presence.active, isFalse);
    expect(b.presence.port, isNull);
    expect(b.server.isRunning, isFalse);
    expect(b.lan.stopCount, greaterThanOrEqualTo(1));
  });

  test('restarts after a stop (pause → resume)', () async {
    final b = build(paired: true);
    await b.presence.start();
    await b.presence.stop();
    await b.presence.start();

    expect(b.presence.active, isTrue);
    expect(b.presence.port, isNotNull);
    expect(b.server.isRunning, isTrue);
  });

  test('is not serving any peer while idle', () async {
    final b = build(paired: true);
    await b.presence.start();

    expect(b.presence.isServing('someone'), isFalse);
  });
}
