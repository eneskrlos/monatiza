/// Public API of the sync module (RF-10).
///
/// Only this file may be imported by other modules. T-13 covers the one-time
/// pairing (RF-10.1); discovery, the encrypted channel and the row exchange
/// come in T-14/T-15.
library;

export 'domain/pairing_secret_store.dart' show PairingSecretStore;
export 'domain/sync_peer_store.dart' show SyncPeerStore;
export 'domain/sync_session.dart' show DiscoveredPeer, SecureSession;
export 'presentation/pair_device_screen.dart' show PairDeviceScreen;
export 'presentation/pair_scan_screen.dart' show PairScanScreen;
export 'presentation/sync_test_screen.dart' show SyncTestScreen;
export 'presentation/pairing_providers.dart'
    show
        isPairedProvider,
        pairingSecretStoreProvider,
        pairingServiceProvider,
        syncClientProvider,
        syncDiscoveryProvider,
        syncPeerStoreProvider,
        syncServerProvider,
        syncSessionServiceProvider;
