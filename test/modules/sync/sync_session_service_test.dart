import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_presence.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/data/sync_session_service.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';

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

/// Advertises as a no-op and never reports a peer.
class _SilentDiscovery implements SyncDiscovery {
  // Broadcast so closing it never hangs when nobody is listening (a
  // single-subscription controller's close() would not complete then).
  final _controller = StreamController<DiscoveredPeer>.broadcast();
  @override
  Future<void> advertise({required int port, required String deviceId}) async {}
  @override
  Stream<DiscoveredPeer> discover({required String ownDeviceId}) =>
      _controller.stream;
  @override
  Stream<SyncDiscoveryEvent> browseDiagnostic({required String ownDeviceId}) =>
      const Stream.empty();
  @override
  Future<void> stop() async => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  SyncSessionService build(PairingSecretStore secrets) {
    final peers = _FakePeers();
    final server = SyncServer(
      secretStore: secrets,
      deviceIdentity: DeviceIdentity(),
      peerStore: peers,
    );
    final presence = SyncPresence(
      server: () async => server,
      discovery: _SilentDiscovery(),
      secretStore: secrets,
      deviceIdentity: DeviceIdentity(),
    );
    addTearDown(presence.stop); // owns the server; close it after the test
    return SyncSessionService(
      presence: presence,
      discovery: _SilentDiscovery(),
      client: SyncClient(
        secretStore: secrets,
        deviceIdentity: DeviceIdentity(),
        peerStore: peers,
      ),
      secretStore: secrets,
      deviceIdentity: DeviceIdentity(),
    );
  }

  test('reports not paired when there is no secret', () async {
    final result = await build(_FakeSecrets(null)).syncNow();
    expect(result, isA<SyncNotPaired>());
  });

  test('reports no peer found when nobody answers in time', () async {
    final secret = Uint8List.fromList(List<int>.generate(32, (i) => i));
    final result = await build(_FakeSecrets(secret))
        .syncNow(timeout: const Duration(milliseconds: 300));
    expect(result, isA<SyncNoPeerFound>());
  });
}
