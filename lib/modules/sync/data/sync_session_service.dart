import 'dart:async';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/lost_category_warning.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';

/// Ties the pieces together (RF-10.2–4): start the local server, advertise,
/// browse for the paired peer, run the handshake and the incremental exchange.
/// This is the engine behind "Sincronizar agora" (RF-10.6).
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

  /// One sync attempt (RF-10.2–4): start the server and advertising, wait for
  /// the paired peer, run the handshake and exchange rows both ways. Everything
  /// is torn down before returning.
  Future<SyncAttempt> syncNow({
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
      final counts = await _connector.exchange(peer, session);
      return SyncConnected(
        session.peerDeviceId,
        pulled: counts.pulled,
        pushed: counts.pushed,
        lostCategories: counts.lost,
      );
    } on TimeoutException {
      return const SyncNoPeerFound();
    } on SyncOutdatedPeerException {
      return const SyncPeerOutdated();
    } on SyncException catch (error) {
      return SyncFailed(error);
    } finally {
      await _lan.stop();
      await _httpServer.stop();
    }
  }
}

/// Outcome of [SyncSessionService.syncNow].
sealed class SyncAttempt {
  const SyncAttempt();
}

/// Synced with the paired peer: [pulled] rows came in, [pushed] went out.
/// [lostCategories] lists hand-picked categories a receipt merge could not keep
/// (T-28, D7), to show the user.
class SyncConnected extends SyncAttempt {
  const SyncConnected(
    this.peerDeviceId, {
    this.pulled = 0,
    this.pushed = 0,
    this.lostCategories = const [],
  });
  final String peerDeviceId;
  final int pulled;
  final int pushed;
  final List<LostCategoryWarning> lostCategories;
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

/// The paired phone runs a different app/schema version: the handshake was
/// rejected before any data was exchanged (T-25, D-75). The user is told to
/// update the app on both phones.
class SyncPeerOutdated extends SyncAttempt {
  const SyncPeerOutdated();
}
