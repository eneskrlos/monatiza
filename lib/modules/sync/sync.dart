/// Public API of the sync module (RF-10).
///
/// Only this file may be imported by other modules. T-13 covers the one-time
/// pairing (RF-10.1); discovery, the encrypted channel and the row exchange
/// come in T-14/T-15.
library;

export 'domain/pairing_secret_store.dart' show PairingSecretStore;
export 'presentation/pair_device_screen.dart' show PairDeviceScreen;
export 'presentation/pair_scan_screen.dart' show PairScanScreen;
export 'presentation/pairing_providers.dart'
    show
        isPairedProvider,
        pairingSecretStoreProvider,
        pairingServiceProvider;
