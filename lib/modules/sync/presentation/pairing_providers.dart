import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/sync/sync_providers.dart';
import 'package:monatiza/modules/sync/data/bonsoir_sync_discovery.dart';
import 'package:monatiza/modules/sync/data/pairing_service.dart';
import 'package:monatiza/modules/sync/data/secure_pairing_secret_store.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_diagnostics.dart';
import 'package:monatiza/modules/sync/data/sync_exchange.dart';
import 'package:monatiza/modules/sync/data/sync_peer_store_drift.dart';
import 'package:monatiza/modules/sync/data/sync_presence.dart';
import 'package:monatiza/modules/sync/data/sync_runner.dart';
import 'package:monatiza/modules/sync/data/sync_server.dart';
import 'package:monatiza/modules/sync/data/sync_session_service.dart';
import 'package:monatiza/modules/sync/domain/pairing_secret_store.dart';
import 'package:monatiza/modules/sync/domain/sync_discovery.dart';
import 'package:monatiza/modules/sync/domain/sync_peer_store.dart';

/// Secure store for the shared pairing secret (RF-10.1).
final pairingSecretStoreProvider = Provider<PairingSecretStore>((ref) {
  return SecurePairingSecretStore();
});

/// Drives the one-time pairing (generate/accept).
final pairingServiceProvider = Provider<PairingService>((ref) {
  return PairingService(
    deviceIdentity: ref.watch(deviceIdentityProvider),
    store: ref.watch(pairingSecretStoreProvider),
  );
});

/// Generates a fresh secret, stores it on this phone and returns the QR content
/// to show. Regenerated each time the "Vincular celular" screen is opened.
final pairingQrDataProvider = FutureProvider.autoDispose<String>((ref) {
  return ref.watch(pairingServiceProvider).generatePairingQr();
});

/// Whether this phone is already paired (a secret is stored).
final isPairedProvider = FutureProvider<bool>((ref) {
  return ref.watch(pairingSecretStoreProvider).hasSecret();
});

/// Local bookkeeping of paired peers in `sync_peer` (T-14, D-63).
final syncPeerStoreProvider = Provider<SyncPeerStore>((ref) {
  return SyncPeerStoreDrift(ref.watch(appDatabaseProvider));
});

/// mDNS discovery/advertising on the LAN (bonsoir).
final syncDiscoveryProvider = Provider<SyncDiscovery>((ref) {
  return BonsoirSyncDiscovery();
});

/// One phone's side of the incremental exchange and merge (RF-10.4/10.5). Async
/// because it needs the live [HlcClock], which is seeded from the database.
final syncExchangeProvider = FutureProvider<SyncExchange>((ref) async {
  final clock = await ref.watch(hlcClockProvider.future);
  final deviceId = await ref.watch(deviceIdProvider.future);
  return SyncExchange(
    db: ref.watch(appDatabaseProvider),
    clock: clock,
    peers: ref.watch(syncPeerStoreProvider),
    deviceId: deviceId,
  );
});

/// Local HTTP server for the handshake and exchange (RF-10.3/10.4).
final syncServerProvider = FutureProvider<SyncServer>((ref) async {
  return SyncServer(
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
    peerStore: ref.watch(syncPeerStoreProvider),
    exchange: await ref.watch(syncExchangeProvider.future),
  );
});

/// Keeps this phone reachable (server + mDNS advertisement) the whole time the
/// app is in the foreground and paired (T-26, D-76). Kept alive (not
/// auto-dispose) so the server and advertisement outlive any single screen; the
/// app root and the pairing screens drive its [SyncPresence.start]/`stop`.
final syncPresenceProvider = Provider<SyncPresence>((ref) {
  return SyncPresence(
    server: () => ref.read(syncServerProvider.future),
    discovery: ref.watch(syncDiscoveryProvider),
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
  );
});

/// Connects to a discovered peer, runs the handshake and exchange (RF-10.3/10.4).
final syncClientProvider = FutureProvider<SyncClient>((ref) async {
  return SyncClient(
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
    peerStore: ref.watch(syncPeerStoreProvider),
    exchange: await ref.watch(syncExchangeProvider.future),
  );
});

/// Orchestrates one "Sincronizar agora" attempt (RF-10.6).
final syncSessionServiceProvider =
    FutureProvider<SyncSessionService>((ref) async {
  return SyncSessionService(
    presence: ref.watch(syncPresenceProvider),
    discovery: ref.watch(syncDiscoveryProvider),
    client: await ref.watch(syncClientProvider.future),
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
  );
});

/// Walks the LAN sync one stage at a time for the temporary T-26 diagnosis
/// screen. Reuses the same server/discovery/client as a normal sync.
final syncDiagnosticsProvider = FutureProvider<SyncDiagnostics>((ref) async {
  return SyncDiagnostics(
    presence: ref.watch(syncPresenceProvider),
    discovery: ref.watch(syncDiscoveryProvider),
    client: await ref.watch(syncClientProvider.future),
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
  );
});

/// Guards sync attempts so a manual run and the automatic on-open run never
/// overlap (RF-10.6, T-17). Kept alive (not auto-dispose) so its in-progress
/// flag is shared across the whole app.
final syncRunnerProvider = Provider<SyncRunner>((ref) {
  return SyncRunner(
    service: () => ref.read(syncSessionServiceProvider.future),
  );
});

/// The known peers with their editable local names (T-17). Reactive: it
/// re-emits whenever `sync_peer` changes — a scan, a rename or a completed sync
/// — so Settings stays in step without a manual refresh (T-26, like T-23).
final syncPeersProvider = StreamProvider<List<SyncPeerInfo>>((ref) {
  return ref.watch(syncPeerStoreProvider).watchPeers();
});
