/// Public API of the sync module (RF-10).
///
/// Only this file may be imported by other modules. It covers the one-time
/// pairing (RF-10.1, T-13), LAN discovery and the encrypted channel
/// (RF-10.2–3, T-14) and the incremental row exchange and merge (RF-10.4–7,
/// T-15).
library;

export 'data/sync_runner.dart'
    show
        SyncRun,
        SyncRunDone,
        SyncRunFailed,
        SyncRunSkippedBusy,
        SyncRunSkippedNoNetwork,
        SyncRunner;
export 'data/sync_session_service.dart'
    show SyncAttempt, SyncConnected, SyncFailed, SyncNoPeerFound, SyncNotPaired;
export 'domain/lost_category_warning.dart' show LostCategoryWarning;
export 'domain/pairing_status.dart'
    show PairingStatus, lastSyncAtOf, pairingStatusOf;
export 'domain/pairing_secret_store.dart' show PairingSecretStore;
export 'domain/sync_peer_store.dart' show SyncPeerInfo, SyncPeerStore;
export 'domain/sync_session.dart' show DiscoveredPeer, SecureSession;
export 'presentation/pair_device_screen.dart' show PairDeviceScreen;
export 'presentation/pair_scan_screen.dart' show PairScanScreen;
export 'presentation/sync_test_screen.dart' show SyncTestScreen;
export 'presentation/sync_diagnostics_screen.dart' show SyncDiagnosticsScreen;
export 'presentation/pairing_providers.dart'
    show
        isPairedProvider,
        pairingSecretStoreProvider,
        pairingServiceProvider,
        syncClientProvider,
        syncDiagnosticsProvider,
        syncDiscoveryProvider,
        syncPeerStoreProvider,
        syncPeersProvider,
        syncPresenceProvider,
        syncRunnerProvider,
        syncServerProvider,
        syncSessionServiceProvider;
