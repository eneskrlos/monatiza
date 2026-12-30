import 'dart:async';

import 'package:monatiza/core/sync/device_identity.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_presence.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/lost_category_warning.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_exceptions.dart';
import 'package:monatiza/modules/sync/domain/sync_session.dart';
import 'package:monatiza/modules/sync/domain/sync_tie_break.dart';

/// Ties the pieces together (RF-10.2–4): ensure this phone is reachable
/// ([SyncPresence] keeps the server and advertisement alive), browse for the
/// paired peer, run the handshake and the incremental exchange. This is the
/// engine behind "Sincronizar agora" (RF-10.6). It does not open or close the
/// server itself — that is [SyncPresence]'s job (T-26, D-76).
class SyncSessionService {
  SyncSessionService({
    required SyncPresence presence,
    required SyncDiscovery discovery,
    required SyncClient client,
    required PairingSecretStore secretStore,
    required DeviceIdentity deviceIdentity,
  })  : _reach = presence,
        _lan = discovery,
        _connector = client,
        _secrets = secretStore,
        _identity = deviceIdentity;

  final SyncPresence _reach;
  final SyncDiscovery _lan;
  final SyncClient _connector;
  final PairingSecretStore _secrets;
  final DeviceIdentity _identity;

  /// One sync attempt (RF-10.2–4). Within [timeout] (the whole budget to
  /// discover, resolve and connect) it tries up to [maxAttempts] times: each
  /// time it resolves the peer fresh (so a stale port is not reused) and
  /// connects; a connection that cannot be reached is retried, but once the
  /// exchange starts it is never retried. The exchange has its own, separate
  /// timeout.
  ///
  /// When [auto] is true (the on-open background run) and the peer is already
  /// syncing us as a client, the phone with the larger device id yields so only
  /// one exchange runs — the simultaneous-sync tie-break (T-26). A manual run or
  /// the diagnostic always proceeds.
  Future<SyncAttempt> syncNow({
    bool auto = false,
    Duration timeout = const Duration(seconds: 20),
    int maxAttempts = 3,
  }) async {
    if (!await _secrets.hasSecret()) return const SyncNotPaired();

    final ownId = await _identity.getOrCreate();
    // Make sure our own server is up and we are advertising before we reach out,
    // so the peer can connect back and find us. Presence owns the lifecycle; we
    // never stop it here.
    await _reach.start();

    final deadline = DateTime.now().add(timeout);
    SyncException? lastConnectError;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) break;

      final DiscoveredPeer peer;
      try {
        peer = await _lan.discover(ownDeviceId: ownId).first.timeout(remaining);
      } on TimeoutException {
        return lastConnectError != null
            ? SyncFailed(lastConnectError)
            : const SyncNoPeerFound();
      }

      // Simultaneous-sync tie-break: on an automatic run, if the peer is already
      // exchanging with us (our server has an open session for it), the larger
      // device id backs off so a single bidirectional round-trip covers both.
      if (shouldYieldToPeer(
        auto: auto,
        ownDeviceId: ownId,
        peerDeviceId: peer.deviceId,
        peerAlreadyExchanging: _reach.isServing(peer.deviceId),
      )) {
        return const SyncNoPeerFound();
      }

      final SecureSession session;
      try {
        session = await _connector.connect(peer);
      } on SyncOutdatedPeerException {
        return const SyncPeerOutdated();
      } on SyncUnavailableException catch (error) {
        // The socket was not reachable this time (a stale record, a port just
        // closed). Nothing has been exchanged yet, so re-discover and retry
        // within the budget.
        lastConnectError = error;
        continue;
      } on SyncException catch (error) {
        return SyncFailed(error);
      }

      // The exchange has started: never retried from here (its own timeout
      // applies). The merge runs in a single transaction, so a cut leaves
      // nothing half-applied.
      try {
        final counts = await _connector.exchange(peer, session);
        return SyncConnected(
          session.peerDeviceId,
          pulled: counts.pulled,
          pushed: counts.pushed,
          lostCategories: counts.lost,
        );
      } on SyncOutdatedPeerException {
        return const SyncPeerOutdated();
      } on SyncException catch (error) {
        return SyncFailed(error);
      }
    }
    return lastConnectError != null
        ? SyncFailed(lastConnectError)
        : const SyncNoPeerFound();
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
