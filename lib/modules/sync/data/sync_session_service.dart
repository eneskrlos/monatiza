import 'dart:async';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';

/// Ties the pieces of T-14 together: start the local server, advertise, browse
/// for the paired peer and run the handshake. It establishes an authenticated
/// session but exchanges no data yet (that is T-15).
class SyncSessionService {
  SyncSessionService({
    required SyncServer server,
    required SyncDiscovery discovery,
    required SyncClient client,
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
  })  : _httpServer = server,
        _lan = discovery,
        _connector = client,
        _secrets = secretStore,
        _identity = deviceIdentity;

  final SyncServer _httpServer;
  final SyncDiscovery _lan;
  final SyncClient _connector;
  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;

  /// One attempt to meet the other phone on the LAN and authenticate (RF-10.2
  /// / 10.3). Starts the server and advertising, waits for the first peer and
  /// connects. Everything is torn down before returning.
  Future<SyncAttempt> findAndConnect({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!await _secrets.hasSecret()) return const SyncNotPaired();

    final ownId = await _identity.getOrCreate();
    final port = await _httpServer.start();
    try {
      await _lan.advertise(port: port, deviceId: ownId);
      final peer =
          await _lan.discover(ownDeviceId: ownId).first.timeout(timeout);
      final session = await _connector.connect(peer);
      return SyncConnected(session.peerDeviceId);
    } on TimeoutException {
      return const SyncNoPeerFound();
    } on SyncException catch (error) {
      return SyncFailed(error);
    } finally {
      await _lan.stop();
      await _httpServer.stop();
    }
  }
}

/// Outcome of [SyncSessionService.findAndConnect].
sealed class SyncAttempt {
  const SyncAttempt();
}

/// Authenticated the paired peer on the LAN.
class SyncConnected extends SyncAttempt {
  const SyncConnected(this.peerDeviceId);
  final String peerDeviceId;
}

/// No peer appeared in time (the other phone is off, or the router isolates
/// clients — guest networks, RF-10.7).
class SyncNoPeerFound extends SyncAttempt {
  const SyncNoPeerFound();
}

/// This phone is not paired yet (T-13 first).
class SyncNotPaired extends SyncAttempt {
  const SyncNotPaired();
}

/// A peer was found but the exchange failed (wrong secret, unreachable, …).
class SyncFailed extends SyncAttempt {
  const SyncFailed(this.error);
  final SyncException error;
}
