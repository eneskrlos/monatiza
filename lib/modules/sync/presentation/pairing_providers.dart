import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:monatiza/core/database/database_providers.dart';
import 'package:monatiza/core/sync/sync_providers.dart';
import 'package:monatiza/modules/sync/data/bonsoir_sync_discovery.dart';
import 'package:monatiza/modules/sync/data/pairing_service.dart';
import 'package:monatiza/modules/sync/data/secure_pairing_secret_store.dart';
import 'package:monatiza/modules/sync/data/sync_client.dart';
import 'package:monatiza/modules/sync/data/sync_peer_store_drift.dart';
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

/// Local HTTP server answering the handshake (RF-10.3).
final syncServerProvider = Provider<SyncServer>((ref) {
  return SyncServer(
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
    peerStore: ref.watch(syncPeerStoreProvider),
  );
});

/// Connects to a discovered peer and runs the handshake (RF-10.3).
final syncClientProvider = Provider<SyncClient>((ref) {
  return SyncClient(
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
    peerStore: ref.watch(syncPeerStoreProvider),
  );
});

/// Orchestrates one discover-and-connect attempt (T-14 diagnostic).
final syncSessionServiceProvider = Provider<SyncSessionService>((ref) {
  return SyncSessionService(
    server: ref.watch(syncServerProvider),
    discovery: ref.watch(syncDiscoveryProvider),
    client: ref.watch(syncClientProvider),
    secretStore: ref.watch(pairingSecretStoreProvider),
    deviceIdentity: ref.watch(deviceIdentityProvider),
  );
});
